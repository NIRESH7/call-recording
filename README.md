# Sales CRM & Android Call Recorder

A complete **2-role (Admin & Sales Team)** Android mobile application + FastAPI backend built for lead management, direct cellular calling, automatic call audio recording, auto-return post-call workflow, and call playback.

## Features

### Admin Role (`admin@salescrm.com` / `admin123`)
- **Dashboard KPIs:** Total Leads, Unassigned Leads, Converted Leads, Total Recorded Calls.
- **Sales Team Management:** Add new sales team members and track live assigned/converted lead counts per salesperson.
- **Add Leads (2 Ways):**
  - Manual entry (Name, Contact, Email, Company, Details).
  - Bulk **Excel (`.xlsx`) / CSV** upload with duplicate-phone protection and optional auto-assign on upload.
- **Lead Assignment (2 Ways):**
  - **Manual Assign:** Assign any lead to a chosen sales employee.
  - **Auto-Assign (Average Load Balancing):** Distributes unassigned leads evenly so every sales rep converges to the average lead count.
- **Call Recordings & History:** Play, pause, replay, and scrub through every sales rep's recorded `.m4a` call audio along with Notes, Remarks, and Lead Status.

### Sales Team Role (`sales1@salescrm.com` / `sales123`, `sales2@salescrm.com` / `sales123`)
- **My Assigned Leads:** View only leads assigned by the Admin.
- **Direct "Call Now" (No Call Picker):** Uses Android `Intent.ACTION_CALL` to dial immediately.
- **Complete Call Audio Recording:** Native Kotlin `CallRecordingService` + `SalesCallAccessibilityService` (non-root Android 10+ Accessibility audio-input sharing during `MODE_IN_CALL`, inspired by `Benojir/Android-Call-Recorder`).
- **Auto-Return to App on Call Cut:** `TelephonyManager` detects `OFFHOOK → IDLE`, finalizes the `.m4a` audio file, and automatically opens the **Post-Call Summary** screen inside the app.
- **Post-Call & History Playback:** Built-in Play/Pause/Replay/Seek audio player, Notes, Remarks, and Lead Status (`Converted`, `Follow-Up`, `In Progress`, `Not Interested`) synced to FastAPI / AWS S3.

## Project Structure
```
sales_crm_app/
├── backend/              # FastAPI + SQLAlchemy (SQLite / AWS RDS) + AWS S3 / local audio storage
│   ├── main.py
│   ├── models.py
│   ├── auth.py
│   ├── database.py
│   ├── storage.py
│   ├── Dockerfile
│   └── docker-compose.yml
├── mobile_app/           # Flutter Android App + Native Kotlin Call Recorder & Auto-Return
│   ├── lib/
│   └── android/app/src/main/kotlin/com/niresh/sales_crm_mobile/
├── sample_leads.xlsx     # Sample Excel file for bulk upload testing
└── AWS_DEPLOY_GUIDE.md   # Step-by-step AWS EC2 + S3 deployment guide
```

## Quick Start

### 1. Run Backend
```powershell
cd backend
pip install -r requirements.txt
python -m uvicorn main:app --host 0.0.0.0 --port 8000 --reload
```
Swagger docs: `http://127.0.0.1:8000/docs`

### 2. Run Android App
```powershell
cd mobile_app
flutter pub get
adb reverse tcp:8000 tcp:8000   # If testing on physical phone over USB
flutter run
```
On the Login screen, tap **Configure AWS / Local Server URL** and set `http://127.0.0.1:8000` (USB) or `http://<YOUR_AWS_EC2_IP>:8000`.
