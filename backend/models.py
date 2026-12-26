from datetime import datetime
from sqlalchemy import Boolean, Column, DateTime, ForeignKey, Integer, String, Text
from sqlalchemy.orm import relationship
from database import Base


class User(Base):
    __tablename__ = "users"

    id = Column(Integer, primary_key=True, index=True)
    name = Column(String(120), nullable=False)
    email = Column(String(150), unique=True, index=True, nullable=False)
    phone = Column(String(30), default="")
    password_hash = Column(String(255), nullable=False)
    role = Column(String(20), nullable=False, default="sales")  # "admin" or "sales"
    is_active = Column(Boolean, default=True)
    created_at = Column(DateTime, default=datetime.utcnow)

    leads = relationship("Lead", back_populates="assignee")
    calls = relationship("CallLog", back_populates="sales_user")


class Lead(Base):
    __tablename__ = "leads"

    id = Column(Integer, primary_key=True, index=True)
    name = Column(String(150), nullable=False)
    phone = Column(String(30), index=True, nullable=False)
    email = Column(String(150), default="")
    company = Column(String(150), default="")
    details = Column(Text, default="")
    status = Column(String(40), default="New")  # New, In Progress, Follow-Up, Converted, Not Interested
    assigned_to = Column(Integer, ForeignKey("users.id"), nullable=True)
    created_at = Column(DateTime, default=datetime.utcnow)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)

    assignee = relationship("User", back_populates="leads")
    calls = relationship("CallLog", back_populates="lead", cascade="all, delete-orphan")


class CallLog(Base):
    __tablename__ = "call_logs"

    id = Column(Integer, primary_key=True, index=True)
    lead_id = Column(Integer, ForeignKey("leads.id"), nullable=False)
    sales_user_id = Column(Integer, ForeignKey("users.id"), nullable=False)
    phone_number = Column(String(30), nullable=False)
    duration_seconds = Column(Integer, default=0)
    audio_filename = Column(String(255), default="")
    audio_url = Column(Text, default="")
    notes = Column(Text, default="")
    remarks = Column(Text, default="")
    lead_status_after = Column(String(40), default="Follow-Up")
    called_at = Column(DateTime, default=datetime.utcnow)

    lead = relationship("Lead", back_populates="calls")
    sales_user = relationship("User", back_populates="calls")
