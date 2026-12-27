import csv
import io
import os
import re
import uuid
from datetime import datetime
from typing import List, Optional
from urllib.parse import urlencode

import httpx
import openpyxl
from dotenv import load_dotenv
from fastapi import Depends, FastAPI, File, Form, HTTPException, Request, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import Response
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel
from sqlalchemy import func
from sqlalchemy.orm import Session

load_dotenv()

from auth import create_access_token, get_current_user, hash_password, require_admin, verify_password
from database import Base, SessionLocal, engine, get_db
from models import CallLog, Lead, User
from storage import UPLOAD_DIR, save_call_audio

Base.metadata.create_all(bind=engine)

app = FastAPI(title="Sales CRM & Call Recorder API", version="1.0.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.mount("/recordings", StaticFiles(directory=str(UPLOAD_DIR)), name="recordings")


def seed_default_users():
    db = SessionLocal()
    try:
        if not db.query(User).filter(User.email == "admin@salescrm.com").first():
            db.add(
                User(
                    name="Admin Manager",
                    email="admin@salescrm.com",
                    phone="9999900001",
                    password_hash=hash_password("admin123"),
                    role="admin",
                )
            )
        if not db.query(User).filter(User.email == "sales1@salescrm.com").first():
            db.add(
                User(
                    name="Arun (Sales)",
                    email="sales1@salescrm.com",
                    phone="9999900002",
                    password_hash=hash_password("sales123"),
                    role="sales",
                )
            )
        if not db.query(User).filter(User.email == "sales2@salescrm.com").first():
            db.add(
                User(
                    name="Priya (Sales)",
                    email="sales2@salescrm.com",
                    phone="9999900003",
                    password_hash=hash_password("sales123"),
                    role="sales",
                )
            )
        db.commit()
    finally:
        db.close()


seed_default_users()


# ---------------- Pydantic Schemas ----------------
class LoginRequest(BaseModel):
    email: str
    password: str


class CreateSalesRequest(BaseModel):
    name: str
    email: str
    phone: str = ""
    password: str


class CreateLeadRequest(BaseModel):
    name: str
    phone: str
    email: str = ""
    company: str = ""
    details: str = ""
    assigned_to: Optional[int] = None


class ManualAssignRequest(BaseModel):
    lead_ids: List[int]
    sales_user_id: int


class UpdateCallRequest(BaseModel):
    notes: Optional[str] = None
    remarks: Optional[str] = None
    lead_status_after: Optional[str] = None


class CloudDialRequest(BaseModel):
    lead_id: int
    sales_phone: Optional[str] = None


def normalize_e164(phone: str, default_country: str = "+91") -> str:
    cleaned = re.sub(r"[^\d+]", "", (phone or "").strip())
    if not cleaned:
        return ""
    if cleaned.startswith("+"):
        return cleaned
    if len(cleaned) == 10:
        return f"{default_country}{cleaned}"
    if len(cleaned) == 12 and cleaned.startswith("91"):
        return f"+{cleaned}"
    return f"+{cleaned}"


def get_twilio_config() -> dict:
    sid = os.getenv("TWILIO_ACCOUNT_SID", "").strip()
    token = os.getenv("TWILIO_AUTH_TOKEN", "").strip()
    from_num = os.getenv("TWILIO_FROM_NUMBER", "").strip()
    public_url = os.getenv("PUBLIC_BASE_URL", "http://3.109.200.133:8000").strip().rstrip("/")
    return {
        "configured": bool(sid and token and from_num),
        "account_sid": sid,
        "auth_token": token,
        "from_number": from_num,
        "public_base_url": public_url,
    }


def serialize_lead(lead: Lead, db: Session):
    call_count = db.query(func.count(CallLog.id)).filter(CallLog.lead_id == lead.id).scalar() or 0
    return {
        "id": lead.id,
        "name": lead.name,
        "phone": lead.phone,
        "email": lead.email,
        "company": lead.company,
        "details": lead.details,
        "status": lead.status,
        "assigned_to": lead.assigned_to,
        "assigned_to_name": lead.assignee.name if lead.assignee else None,
        "call_count": call_count,
        "created_at": lead.created_at.isoformat() if lead.created_at else None,
    }


def serialize_call(call: CallLog):
    return {
        "id": call.id,
        "lead_id": call.lead_id,
        "lead_name": call.lead.name if call.lead else "",
        "sales_user_id": call.sales_user_id,
        "sales_user_name": call.sales_user.name if call.sales_user else "",
        "phone_number": call.phone_number,
        "duration_seconds": call.duration_seconds,
        "audio_filename": call.audio_filename,
        "audio_url": call.audio_url,
        "notes": call.notes,
        "remarks": call.remarks,
        "lead_status_after": call.lead_status_after,
        "called_at": call.called_at.isoformat() if call.called_at else None,
    }


def auto_assign_unassigned_leads(db: Session) -> dict:
    """
    Distributes all unassigned leads across active sales members evenly
    so every sales member converges to the average lead count.
    """
    sales_users = (
        db.query(User).filter(User.role == "sales", User.is_active == True).all()
    )
    if not sales_users:
        raise HTTPException(status_code=400, detail="No active sales team members found")

    unassigned = (
        db.query(Lead)
        .filter(Lead.assigned_to == None)
        .order_by(Lead.id.asc())
        .all()
    )
    if not unassigned:
        return {"assigned_count": 0, "message": "No unassigned leads to distribute"}

    # Build current load count for each sales member
    counts = {
        u.id: (
            db.query(func.count(Lead.id)).filter(Lead.assigned_to == u.id).scalar() or 0
        )
        for u in sales_users
    }

    for lead in unassigned:
        # Pick the salesperson with the minimum current lead count
        target_id = min(counts, key=lambda uid: (counts[uid], uid))
        lead.assigned_to = target_id
        lead.updated_at = datetime.utcnow()
        counts[target_id] += 1

    db.commit()
    return {
        "assigned_count": len(unassigned),
        "distribution": [
            {"sales_user_id": u.id, "name": u.name, "total_leads": counts[u.id]}
            for u in sales_users
        ],
    }


# ---------------- Health & Auth ----------------
@app.get("/api/health")
def health():
    return {"status": "ok", "service": "Sales CRM & Call Recorder API"}


@app.post("/api/auth/login")
def login(body: LoginRequest, db: Session = Depends(get_db)):
    user = db.query(User).filter(User.email == body.email.strip().lower()).first()
    if not user or not verify_password(body.password, user.password_hash):
        raise HTTPException(status_code=401, detail="Invalid email or password")
    token = create_access_token(user)
    return {
        "access_token": token,
        "token_type": "bearer",
        "user": {
            "id": user.id,
            "name": user.name,
            "email": user.email,
            "phone": user.phone,
            "role": user.role,
        },
    }


@app.get("/api/auth/me")
def me(user: User = Depends(get_current_user)):
    return {
        "id": user.id,
        "name": user.name,
        "email": user.email,
        "phone": user.phone,
        "role": user.role,
    }


# ---------------- Admin: Sales Team Management ----------------
@app.post("/api/admin/sales")
def add_sales_member(
    body: CreateSalesRequest,
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    email = body.email.strip().lower()
    if db.query(User).filter(User.email == email).first():
        raise HTTPException(status_code=400, detail="Email already registered")
    user = User(
        name=body.name.strip(),
        email=email,
        phone=body.phone.strip(),
        password_hash=hash_password(body.password),
        role="sales",
    )
    db.add(user)
    db.commit()
    db.refresh(user)
    return {
        "id": user.id,
        "name": user.name,
        "email": user.email,
        "phone": user.phone,
        "role": user.role,
        "assigned_leads": 0,
        "converted_leads": 0,
    }


@app.get("/api/admin/sales")
def list_sales_members(
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    members = db.query(User).filter(User.role == "sales", User.is_active == True).all()
    result = []
    for m in members:
        assigned = db.query(func.count(Lead.id)).filter(Lead.assigned_to == m.id).scalar() or 0
        converted = (
            db.query(func.count(Lead.id))
            .filter(Lead.assigned_to == m.id, Lead.status == "Converted")
            .scalar()
            or 0
        )
        calls = db.query(func.count(CallLog.id)).filter(CallLog.sales_user_id == m.id).scalar() or 0
        result.append(
            {
                "id": m.id,
                "name": m.name,
                "email": m.email,
                "phone": m.phone,
                "assigned_leads": assigned,
                "converted_leads": converted,
                "total_calls": calls,
            }
        )
    return {"count": len(result), "sales_team": result}


# ---------------- Admin: Leads (Manual + Bulk Excel + Assignment) ----------------
@app.get("/api/admin/dashboard")
def admin_dashboard(
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    total_leads = db.query(func.count(Lead.id)).scalar() or 0
    unassigned = db.query(func.count(Lead.id)).filter(Lead.assigned_to == None).scalar() or 0
    converted = db.query(func.count(Lead.id)).filter(Lead.status == "Converted").scalar() or 0
    total_calls = db.query(func.count(CallLog.id)).scalar() or 0
    total_sales = db.query(func.count(User.id)).filter(User.role == "sales").scalar() or 0
    return {
        "total_leads": total_leads,
        "unassigned_leads": unassigned,
        "converted_leads": converted,
        "total_calls": total_calls,
        "total_sales_members": total_sales,
    }


@app.post("/api/admin/leads")
def create_lead_manual(
    body: CreateLeadRequest,
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    lead = Lead(
        name=body.name.strip(),
        phone=body.phone.strip(),
        email=body.email.strip(),
        company=body.company.strip(),
        details=body.details.strip(),
        assigned_to=body.assigned_to,
        status="New",
    )
    db.add(lead)
    db.commit()
    db.refresh(lead)
    return serialize_lead(lead, db)


@app.post("/api/admin/leads/upload-excel")
async def upload_leads_excel(
    file: UploadFile = File(...),
    auto_assign: bool = Form(False),
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    raw = await file.read()
    filename = (file.filename or "").lower()
    rows = []

    if filename.endswith(".csv"):
        text = raw.decode("utf-8-sig", errors="ignore")
        reader = csv.DictReader(io.StringIO(text))
        rows = list(reader)
    elif filename.endswith(".xlsx") or filename.endswith(".xlsm"):
        wb = openpyxl.load_workbook(io.BytesIO(raw), data_only=True)
        ws = wb.active
        raw_rows = list(ws.iter_rows(values_only=True))
        if not raw_rows:
            raise HTTPException(status_code=400, detail="Excel file is empty")
        headers = [str(h or "").strip().lower() for h in raw_rows[0]]
        for r in raw_rows[1:]:
            row_dict = {headers[i]: ("" if r[i] is None else str(r[i]).strip()) for i in range(min(len(headers), len(r)))}
            rows.append(row_dict)
    else:
        raise HTTPException(status_code=400, detail="Upload a .xlsx or .csv file")

    def pick(d: dict, keys: list[str]) -> str:
        norm = {k.strip().lower(): str(v or "").strip() for k, v in d.items() if k}
        for k in keys:
            if norm.get(k):
                return norm[k]
        return ""

    added = 0
    skipped = 0
    existing_phones = {p[0] for p in db.query(Lead.phone).all()}

    for r in rows:
        name = pick(r, ["name", "lead name", "full name", "customer", "client"])
        phone = pick(r, ["phone", "contact", "mobile", "phone number", "contact number", "number"])
        email = pick(r, ["email", "mail", "email id"])
        company = pick(r, ["company", "organization", "business"])
        details = pick(r, ["details", "info", "information", "notes", "remarks", "description"])

        if not name or not phone or phone in existing_phones:
            skipped += 1
            continue

        db.add(
            Lead(
                name=name,
                phone=phone,
                email=email,
                company=company,
                details=details,
                status="New",
            )
        )
        existing_phones.add(phone)
        added += 1

    db.commit()

    assign_result = None
    if auto_assign and added > 0:
        assign_result = auto_assign_unassigned_leads(db)

    return {
        "added": added,
        "skipped": skipped,
        "auto_assign_result": assign_result,
    }


@app.get("/api/admin/leads")
def list_all_leads(
    unassigned_only: bool = False,
    assigned_to: Optional[int] = None,
    status: Optional[str] = None,
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    q = db.query(Lead)
    if unassigned_only:
        q = q.filter(Lead.assigned_to == None)
    if assigned_to is not None:
        q = q.filter(Lead.assigned_to == assigned_to)
    if status:
        q = q.filter(Lead.status == status)
    leads = q.order_by(Lead.id.desc()).all()
    return {"count": len(leads), "leads": [serialize_lead(l, db) for l in leads]}


@app.post("/api/admin/leads/assign-manual")
def assign_leads_manual(
    body: ManualAssignRequest,
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    sales_user = (
        db.query(User)
        .filter(User.id == body.sales_user_id, User.role == "sales", User.is_active == True)
        .first()
    )
    if not sales_user:
        raise HTTPException(status_code=404, detail="Sales member not found")

    updated = (
        db.query(Lead)
        .filter(Lead.id.in_(body.lead_ids))
        .update({"assigned_to": sales_user.id, "updated_at": datetime.utcnow()}, synchronize_session=False)
    )
    db.commit()
    return {"assigned_count": updated, "assigned_to": sales_user.name}


@app.post("/api/admin/leads/assign-auto")
def assign_leads_auto(
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    return auto_assign_unassigned_leads(db)


# ---------------- Sales: My Assigned Leads ----------------
@app.get("/api/sales/leads")
def my_assigned_leads(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    q = db.query(Lead)
    if user.role != "admin":
        q = q.filter(Lead.assigned_to == user.id)
    leads = q.order_by(Lead.id.desc()).all()
    return {"count": len(leads), "leads": [serialize_lead(l, db) for l in leads]}


# ---------------- Call Logs + Audio Recording Upload ----------------
@app.post("/api/calls")
async def create_call_log(
    request: Request,
    lead_id: int = Form(...),
    phone_number: str = Form(...),
    duration_seconds: int = Form(0),
    notes: str = Form(""),
    remarks: str = Form(""),
    lead_status_after: str = Form("Follow-Up"),
    audio: Optional[UploadFile] = File(None),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    lead = db.query(Lead).filter(Lead.id == lead_id).first()
    if not lead:
        raise HTTPException(status_code=404, detail="Lead not found")

    audio_filename = ""
    audio_url = ""
    if audio and audio.filename:
        base_url = str(request.base_url)
        audio_filename, audio_url = await save_call_audio(audio, base_url)

    call_log = CallLog(
        lead_id=lead.id,
        sales_user_id=user.id,
        phone_number=phone_number.strip(),
        duration_seconds=duration_seconds,
        audio_filename=audio_filename,
        audio_url=audio_url,
        notes=notes.strip(),
        remarks=remarks.strip(),
        lead_status_after=lead_status_after.strip() or "Follow-Up",
    )
    db.add(call_log)

    # Also update the lead's current status
    if lead_status_after.strip():
        lead.status = lead_status_after.strip()
        lead.updated_at = datetime.utcnow()

    db.commit()
    db.refresh(call_log)
    return serialize_call(call_log)


@app.get("/api/calls")
def list_call_logs(
    lead_id: Optional[int] = None,
    sales_user_id: Optional[int] = None,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    q = db.query(CallLog)
    if user.role != "admin":
        q = q.filter(CallLog.sales_user_id == user.id)
    elif sales_user_id is not None:
        q = q.filter(CallLog.sales_user_id == sales_user_id)
    if lead_id is not None:
        q = q.filter(CallLog.lead_id == lead_id)

    calls = q.order_by(CallLog.called_at.desc()).all()
    return {"count": len(calls), "calls": [serialize_call(c) for c in calls]}


@app.patch("/api/calls/{call_id}")
def update_call_log(
    call_id: int,
    body: UpdateCallRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    call = db.query(CallLog).filter(CallLog.id == call_id).first()
    if not call:
        raise HTTPException(status_code=404, detail="Call log not found")
    if user.role != "admin" and call.sales_user_id != user.id:
        raise HTTPException(status_code=403, detail="Not authorized")

    if body.notes is not None:
        call.notes = body.notes.strip()
    if body.remarks is not None:
        call.remarks = body.remarks.strip()
    if body.lead_status_after is not None:
        call.lead_status_after = body.lead_status_after.strip()
        if call.lead:
            call.lead.status = body.lead_status_after.strip()
            call.lead.updated_at = datetime.utcnow()

    db.commit()
    db.refresh(call)
    return serialize_call(call)


# ---------------- Cloud Click-to-Call (Twilio HD 2-Way Recording) ----------------
@app.get("/api/calls/cloud/status")
def cloud_call_status(_: User = Depends(get_current_user)):
    cfg = get_twilio_config()
    return {
        "configured": cfg["configured"],
        "provider": "twilio",
        "from_number": cfg["from_number"] if cfg["configured"] else "",
    }


@app.post("/api/calls/cloud/dial")
async def cloud_dial_lead(
    body: CloudDialRequest,
    request: Request,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    cfg = get_twilio_config()
    if not cfg["configured"]:
        raise HTTPException(
            status_code=503,
            detail="Twilio Cloud Calling is not configured on the server yet. Falling back to Free SIM Call.",
        )

    lead = db.query(Lead).filter(Lead.id == body.lead_id).first()
    if not lead:
        raise HTTPException(status_code=404, detail="Lead not found")

    sales_phone = normalize_e164(body.sales_phone or user.phone or "")
    client_phone = normalize_e164(lead.phone or "")
    if not sales_phone or not client_phone:
        raise HTTPException(status_code=400, detail="Valid salesperson and client phone numbers are required")

    call_log = CallLog(
        lead_id=lead.id,
        sales_user_id=user.id,
        phone_number=lead.phone.strip(),
        duration_seconds=0,
        notes="Cloud Call (Twilio HD 2-Way)",
        remarks="",
        lead_status_after="In Progress",
    )
    db.add(call_log)
    db.commit()
    db.refresh(call_log)

    public_base = cfg["public_base_url"] or str(request.base_url).rstrip("/")
    twiml_qs = urlencode({"call_id": call_log.id, "client_phone": client_phone})
    twiml_url = f"{public_base}/api/calls/cloud/twiml?{twiml_qs}"

    twilio_endpoint = f"https://api.twilio.com/2010-04-01/Accounts/{cfg['account_sid']}/Calls.json"
    async with httpx.AsyncClient(timeout=20.0) as client:
        resp = await client.post(
            twilio_endpoint,
            auth=(cfg["account_sid"], cfg["auth_token"]),
            data={
                "To": sales_phone,
                "From": cfg["from_number"],
                "Url": twiml_url,
                "Method": "POST",
            },
        )

    if resp.status_code >= 300:
        raise HTTPException(status_code=502, detail=f"Twilio error: {resp.text[:250]}")

    tw_data = resp.json()
    return {
        "call_id": call_log.id,
        "twilio_call_sid": tw_data.get("sid", ""),
        "sales_phone": sales_phone,
        "client_phone": client_phone,
        "message": "Ringing your phone now. Answer to connect with the client in HD 2-way recording.",
    }


@app.api_route("/api/calls/cloud/twiml", methods=["GET", "POST"])
async def cloud_call_twiml(call_id: int, client_phone: str):
    cfg = get_twilio_config()
    callback_url = f"{cfg['public_base_url']}/api/calls/cloud/recording-callback?call_id={call_id}"
    safe_client = client_phone.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
    safe_from = cfg["from_number"].replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
    safe_cb = callback_url.replace("&", "&amp;")

    xml = (
        '<?xml version="1.0" encoding="UTF-8"?>'
        "<Response>"
        f'<Dial callerId="{safe_from}" record="record-from-answer-dual" '
        f'recordingStatusCallback="{safe_cb}" recordingStatusCallbackMethod="POST">'
        f"<Number>{safe_client}</Number>"
        "</Dial>"
        "</Response>"
    )
    return Response(content=xml, media_type="application/xml")


@app.post("/api/calls/cloud/recording-callback")
async def cloud_recording_callback(
    request: Request,
    call_id: int,
    db: Session = Depends(get_db),
):
    form = await request.form()
    recording_url = str(form.get("RecordingUrl", "")).strip()
    recording_duration = int(str(form.get("RecordingDuration", "0") or "0"))

    call = db.query(CallLog).filter(CallLog.id == call_id).first()
    if not call or not recording_url:
        return {"status": "ignored"}

    cfg = get_twilio_config()
    mp3_url = recording_url if recording_url.endswith(".mp3") else f"{recording_url}.mp3"
    filename = f"cloud_call_{call_id}_{uuid.uuid4().hex[:8]}.mp3"
    dest = UPLOAD_DIR / filename

    try:
        async with httpx.AsyncClient(timeout=30.0, follow_redirects=True) as client:
            r = await client.get(mp3_url, auth=(cfg["account_sid"], cfg["auth_token"]))
            if r.status_code == 200 and len(r.content) > 512:
                dest.write_bytes(r.content)
                call.audio_filename = filename
                call.audio_url = f"{cfg['public_base_url']}/recordings/{filename}"
                if recording_duration > 0:
                    call.duration_seconds = recording_duration
                db.commit()
                return {"status": "saved", "audio_url": call.audio_url}
    except Exception:
        pass

    return {"status": "download_failed"}
