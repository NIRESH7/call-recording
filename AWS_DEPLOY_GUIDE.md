# AWS Deployment Guide (EC2 + S3) — Sales CRM & Call Recorder

## 1. Create an S3 Bucket for Call Audio (Optional — Works on Local Disk Too)
1. Open **AWS Console → S3 → Create bucket** (e.g., `niresh-sales-crm-recordings`, Region: `ap-south-1`).
2. Create an IAM user with `AmazonS3FullAccess` (or scoped `s3:PutObject`, `s3:GetObject` on that bucket) and note the Access Key + Secret Key.

## 2. Launch an Ubuntu EC2 Instance (Free Tier `t2.micro` / `t3.micro`)
1. Open **EC2 → Launch Instance → Ubuntu 22.04 LTS**.
2. In **Security Group → Inbound Rules**, allow:
   - `SSH (22)` from your IP
   - `Custom TCP (8000)` from `0.0.0.0/0` (for the FastAPI backend)

## 3. Deploy FastAPI Backend on EC2
SSH into your EC2 instance and run:
```bash
sudo apt update && sudo apt install -y python3-pip python3-venv
# Copy the backend/ folder to EC2 (via scp or git clone)
cd sales_crm_app/backend
python3 -m venv venv && source venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
nano .env   # Add your AWS_S3_BUCKET, AWS keys, and JWT_SECRET
uvicorn main:app --host 0.0.0.0 --port 8000
```
*(Or run `docker compose up -d --build` if Docker is installed.)*

## 4. Connect the Android APK to Your EC2 IP
In the Flutter app's Login screen (tap **Server URL**), enter:
`http://<YOUR_EC2_PUBLIC_IP>:8000`
and log in with:
- **Admin:** `admin@salescrm.com` / `admin123`
- **Sales 1:** `sales1@salescrm.com` / `sales123`
- **Sales 2:** `sales2@salescrm.com` / `sales123`
