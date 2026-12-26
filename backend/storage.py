import os
import uuid
from pathlib import Path
import boto3
from fastapi import UploadFile

UPLOAD_DIR = Path(__file__).parent / "uploads" / "recordings"
UPLOAD_DIR.mkdir(parents=True, exist_ok=True)

AWS_S3_BUCKET = os.getenv("AWS_S3_BUCKET", "").strip()
AWS_REGION = os.getenv("AWS_REGION", "ap-south-1").strip()


async def save_call_audio(file: UploadFile, base_url: str) -> tuple[str, str]:
    """
    Saves call audio to AWS S3 if AWS_S3_BUCKET is configured,
    otherwise saves locally under backend/uploads/recordings/ for instant local testing.
    Returns (filename, playable_url).
    """
    ext = Path(file.filename or "recording.m4a").suffix or ".m4a"
    unique_name = f"call_{uuid.uuid4().hex}{ext}"
    content = await file.read()

    if AWS_S3_BUCKET:
        s3 = boto3.client("s3", region_name=AWS_REGION)
        key = f"recordings/{unique_name}"
        content_type = file.content_type or "audio/mp4"
        s3.put_object(
            Bucket=AWS_S3_BUCKET,
            Key=key,
            Body=content,
            ContentType=content_type,
        )
        url = s3.generate_presigned_url(
            "get_object",
            Params={"Bucket": AWS_S3_BUCKET, "Key": key},
            ExpiresIn=7 * 24 * 3600,
        )
        return unique_name, url

    local_path = UPLOAD_DIR / unique_name
    local_path.write_bytes(content)
    clean_base = base_url.rstrip("/")
    return unique_name, f"{clean_base}/recordings/{unique_name}"
