
import os
import io
import base64
import secrets
import smtplib
import re
import hashlib
from datetime import date
from pathlib import Path
from threading import Lock
from datetime import datetime, timedelta, timezone
from email.message import EmailMessage
from fastapi import Form
from dotenv import load_dotenv
from fastapi import (
    FastAPI,
    HTTPException,
    status,
    UploadFile,
    File,
    Depends,
)
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
import jwt
from jwt.exceptions import InvalidTokenError
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, EmailStr, Field
from pwdlib import PasswordHash
from sqlalchemy import text
from sqlalchemy.exc import IntegrityError, SQLAlchemyError
from PIL import Image, UnidentifiedImageError
from ultralytics import YOLO

from database import engine
from fastapi import (
    FastAPI,
    HTTPException,
    status,
    UploadFile,
    File,
    Form,
    Depends,
)

from pydantic import BaseModel, EmailStr, Field, field_validator

# =========================================================
# CONFIGURATION
# =========================================================

load_dotenv()

app = FastAPI(
    title="FryCount API",
    description="Milkfish Fry Counting and Density Estimation System",
    version="1.3.0",
)

password_hasher = PasswordHash.recommended()

# =========================================================
# JWT AUTHENTICATION CONFIGURATION
# =========================================================

JWT_SECRET_KEY = os.getenv("JWT_SECRET_KEY")
JWT_ALGORITHM = os.getenv("JWT_ALGORITHM", "HS256")

JWT_ACCESS_TOKEN_EXPIRE_MINUTES = int(
    os.getenv("JWT_ACCESS_TOKEN_EXPIRE_MINUTES", "60")
)

if not JWT_SECRET_KEY or JWT_SECRET_KEY == "REPLACE_WITH_A_RANDOM_SECRET_KEY":
    raise RuntimeError("JWT_SECRET_KEY is missing or invalid in backend/.env")

security_scheme = HTTPBearer()

OTP_EXPIRY_MINUTES = 3
OTP_MAX_ATTEMPTS = 3
PRIVACY_POLICY_VERSION = "1.0"

# YOLO CONFIGURATION
MODEL_PATH = (
    Path(__file__).resolve().parent
    / "models"
    / "milkfish_best.pt"
)

CONFIDENCE_THRESHOLD = 0.35
IMAGE_SIZE = 640
MAX_IMAGE_SIZE = 10 * 1024 * 1024

yolo_model = None
model_lock = Lock()


# =========================================================
# CORS CONFIGURATION
# =========================================================

app.add_middleware(
    CORSMiddleware,
    allow_origins=[
        "http://localhost:51405",
        "http://127.0.0.1:51405",
        "http://localhost:5000",
        "http://127.0.0.1:5000",
    ],
    allow_origin_regex=r"https?://(localhost|127\.0\.0\.1)(:\d+)?",
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


# =========================================================
# REQUEST MODELS
# =========================================================


class RegisterRequest(BaseModel):
    full_name: str = Field(min_length=2, max_length=150)
    email: EmailStr
    phone_number: str | None = Field(default=None, max_length=30)

    username: str = Field(min_length=6, max_length=20)
    first_name: str = Field(min_length=1, max_length=50)
    middle_name: str | None = Field(default=None, max_length=50)
    family_name: str = Field(min_length=1, max_length=50)
    name_extension: str | None = Field(default=None, max_length=20)

    birthdate: date

    # Evaluation Survey - Position / Role
    position_roles: list[str] = Field(min_length=1, max_length=4)
    position_other: str | None = Field(default=None, max_length=150)


    password: str = Field(min_length=8, max_length=64)
    privacy_consent: bool

    security_question_1_id: int
    security_answer_1: str = Field(min_length=1, max_length=255)

    security_question_2_id: int
    security_answer_2: str = Field(min_length=1, max_length=255)

    security_question_3_id: int
    security_answer_3: str = Field(min_length=1, max_length=255)



    @field_validator("position_roles")
    @classmethod
    def validate_position_roles(cls, values):
        allowed = {
            "Fish Farmer",
            "Hatchery Personnel",
            "Fisheries",
            "Other",
        }

        if len(values) != len(set(values)):
            raise ValueError("Duplicate positions are not allowed.")

        if not set(values).issubset(allowed):
            raise ValueError("Invalid position or role selected.")

        if "Other" in values:
            return values

        return values

    @field_validator("position_other")
    @classmethod
    def validate_position_other(cls, value, info):
        roles = info.data.get("position_roles", [])

        if "Other" in roles and not (value and value.strip()):
            raise ValueError("Please specify your other position.")

        return value.strip() if value else None




class LoginRequest(BaseModel):
    email: EmailStr
    password: str = Field(min_length=1, max_length=128)

class LoginRequest(BaseModel):

    email: EmailStr

    password: str = Field(min_length=1, max_length=128)

class UpdateDisplayNameRequest(BaseModel):
    full_name: str = Field(min_length=2, max_length=150)

class SystemSettingsUpdateRequest(BaseModel):
    system_name: str = Field(min_length=1, max_length=150)
    allow_registration: bool
    confidence_threshold: float = Field(ge=0.001, le=1.0)
    notifications_enabled: bool



class UpdateUserStatusRequest(BaseModel):
    is_active: bool


class VerifyEmailOTPRequest(BaseModel):
    email: EmailStr
    otp: str = Field(pattern=r"^\d{6}$")

class VerifyLoginOTPRequest(BaseModel):
    email: EmailStr
    otp: str = Field(pattern=r"^\d{6}$")

class ResendEmailOTPRequest(BaseModel):
    email: EmailStr

class ChangePasswordRequest(BaseModel):
    otp: str = Field(pattern=r"^\d{6}$")
    new_password: str = Field(min_length=8, max_length=128)



# =========================================================
# FORGOT PASSWORD REQUEST MODELS
# =========================================================

class ForgotPasswordCaptchaRequest(BaseModel):
    username: str = Field(min_length=6, max_length=20)


class ForgotPasswordCaptchaVerifyRequest(BaseModel):
    challenge_token: str = Field(min_length=20)
    username: str = Field(min_length=6, max_length=20)
    captcha_answer: str = Field(min_length=1, max_length=20)


class SecurityAnswerItem(BaseModel):
    question_id: int
    answer: str = Field(min_length=1, max_length=255)


class ForgotPasswordSecurityVerifyRequest(BaseModel):
    challenge_token: str = Field(min_length=20)
    answers: list[SecurityAnswerItem] = Field(
        min_length=3,
        max_length=3
    )


class ForgotPasswordOTPRequest(BaseModel):
    reset_token: str = Field(min_length=20)


class ForgotPasswordOTPVerifyRequest(BaseModel):
    reset_token: str = Field(min_length=20)
    otp: str = Field(pattern=r"^\d{6}$")


class ForgotPasswordResetRequest(BaseModel):
    reset_token: str = Field(min_length=20)
    new_password: str = Field(min_length=8, max_length=64)
# =========================================================
# JWT TOKEN GENERATION
# =========================================================

def create_access_token(user_id: int, role: str) -> str:
    now = datetime.now(timezone.utc)

    expire = now + timedelta(
        minutes=JWT_ACCESS_TOKEN_EXPIRE_MINUTES
    )

    payload = {
        "sub": str(user_id),
        "role": role,
        "iat": now,
        "exp": expire,
    }

    return jwt.encode(
        payload,
        JWT_SECRET_KEY,
        algorithm=JWT_ALGORITHM,
    )



# =========================================================
# JWT TOKEN VERIFICATION
# =========================================================

def get_current_user(
    credentials: HTTPAuthorizationCredentials = Depends(security_scheme),
):
    token = credentials.credentials

    try:
        payload = jwt.decode(
            token,
            JWT_SECRET_KEY,
            algorithms=[JWT_ALGORITHM],
        )

        user_id = payload.get("sub")

        if user_id is None:
            raise HTTPException(
                status_code=401,
                detail="Invalid authentication token.",
            )

        user_id = int(user_id)

    except (InvalidTokenError, ValueError, TypeError):
        raise HTTPException(
            status_code=401,
            detail="Invalid or expired authentication token.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    try:
        with engine.connect() as connection:
            user = connection.execute(
                text("""
                    SELECT id, full_name, email, phone_number, role,
       is_active, email_verified
FROM users
WHERE id = :user_id
                """),
                {"user_id": user_id},
            ).mappings().first()

        if not user or not user["is_active"] or not user["email_verified"]:
            raise HTTPException(
                status_code=401,
                detail="Account is unavailable. Please log in again.",
            )

        return dict(user)

    except SQLAlchemyError as exc:
        raise HTTPException(
            status_code=500,
            detail="Could not verify the user account.",
        ) from exc

@app.get("/api/auth/me")
def get_authenticated_user(
    current_user: dict = Depends(get_current_user),
):
    return {
        "success": True,
        "user": {
            "id": current_user["id"],
            "full_name": current_user["full_name"],
            "email": current_user["email"],
            "phone_number": current_user["phone_number"],
            "role": current_user["role"],
        },
    }

# =========================================================
# ADMIN SYSTEM SETTINGS - GET
# =========================================================

@app.get("/api/admin/system-settings")
def get_system_settings(
    current_user: dict = Depends(get_current_user),
):
    if current_user["role"].lower() != "admin":
        raise HTTPException(
            status_code=403,
            detail="Admin access required.",
        )

    try:
        with engine.connect() as connection:
            settings = connection.execute(
                text("""
                    SELECT
                        system_name,
                        allow_registration,
                        confidence_threshold,
                        notifications_enabled,
                        updated_at
                    FROM public.frycount_system_settings
                    WHERE id = 1
                """)
            ).mappings().first()

        if not settings:
            raise HTTPException(
                status_code=404,
                detail="System settings not found.",
            )

        return dict(settings)

    except SQLAlchemyError as exc:
        raise HTTPException(
            status_code=500,
            detail="Could not retrieve system settings.",
        ) from exc


@app.get("/api/auth/security-questions")
def get_security_questions():
    try:
        with engine.connect() as connection:
            result = connection.execute(
                text("""
                    SELECT id, question_text
                    FROM public.security_questions
                    WHERE is_active = TRUE
                    ORDER BY id ASC
                """)
            )

            questions = [
                {
                    "id": row.id,
                    "question_text": row.question_text
                }
                for row in result
            ]

        return {
            "success": True,
            "questions": questions
        }

    except SQLAlchemyError:
        raise HTTPException(
            status_code=500,
            detail="Unable to retrieve security questions."
        )

# =========================================================
# ADMIN SYSTEM SETTINGS - UPDATE
# =========================================================

@app.put("/api/admin/system-settings")
def update_system_settings(
    data: SystemSettingsUpdateRequest,
    current_user: dict = Depends(get_current_user),
):
    if current_user["role"].lower() != "admin":
        raise HTTPException(
            status_code=403,
            detail="Admin access required.",
        )

    system_name = data.system_name.strip()

    if not system_name:
        raise HTTPException(
            status_code=400,
            detail="System name cannot be empty.",
        )

    try:
        with engine.begin() as connection:
            updated = connection.execute(
                text("""
                    UPDATE public.frycount_system_settings
                    SET
                        system_name = :system_name,
                        allow_registration = :allow_registration,
                        confidence_threshold = :confidence_threshold,
                        notifications_enabled = :notifications_enabled,
                        updated_at = CURRENT_TIMESTAMP
                    WHERE id = 1
                    RETURNING
                        system_name,
                        allow_registration,
                        confidence_threshold,
                        notifications_enabled,
                        updated_at
                """),
                {
                    "system_name": system_name,
                    "allow_registration": data.allow_registration,
                    "confidence_threshold": data.confidence_threshold,
                    "notifications_enabled": data.notifications_enabled,
                },
            ).mappings().first()

        if not updated:
            raise HTTPException(
                status_code=404,
                detail="System settings record not found.",
            )

        return {
            "message": "System settings updated successfully.",
            "settings": dict(updated),
        }

    except SQLAlchemyError as exc:
        raise HTTPException(
            status_code=500,
            detail="Could not update system settings.",
        ) from exc
    
@app.put("/api/user/profile/display-name")
def update_display_name(
    data: UpdateDisplayNameRequest,
    current_user: dict = Depends(get_current_user),
):
    full_name = data.full_name.strip()

    if len(full_name) < 2:
        raise HTTPException(
            status_code=400,
            detail="Display name must contain at least 2 characters.",
        )

    try:
        with engine.begin() as connection:
            updated_user = connection.execute(
                text("""
                    UPDATE users
                    SET full_name = :full_name
                    WHERE id = :user_id
                    RETURNING id, full_name, email
                """),
                {
                    "full_name": full_name,
                    "user_id": int(current_user["id"]),
                },
            ).mappings().first()

            if not updated_user:
                raise HTTPException(
                    status_code=404,
                    detail="User account not found.",
                )

        return {
            "message": "Display name updated successfully.",
            "full_name": updated_user["full_name"],
        }

    except SQLAlchemyError as exc:
        raise HTTPException(
            status_code=500,
            detail="Could not update display name.",
        ) from exc



def require_admin(
    current_user: dict = Depends(get_current_user),
):
    if str(current_user["role"]).lower() != "admin":
        raise HTTPException(
            status_code=403,
            detail="Administrator access required.",
        )

    return current_user


# =========================================================
# USER DASHBOARD API
# =========================================================


@app.get("/api/user/dashboard")
def get_user_dashboard(
    current_user: dict = Depends(get_current_user),
):
    user_id = current_user["id"]

    try:
        with engine.connect() as connection:

            total_analyses = connection.execute(
                text("""
                    SELECT COUNT(*)
                    FROM public.analysis_history
                    WHERE user_id = :user_id
                """),
                {"user_id": user_id},
            ).scalar_one()

            # Get the latest five analyses.
            recent_rows = connection.execute(
                text("""
                    SELECT
                        id,
                        original_filename,
                        milkfish_count,
                        model_name,
                        confidence_threshold,
                        density_method,
                        measurement_value,
                        estimated_density,
                        created_at
                    FROM public.analysis_history
                    WHERE user_id = :user_id
                    ORDER BY created_at DESC
                    LIMIT 5
                """),
                {"user_id": user_id},
            ).mappings().all()

        recent_analyses = []

        for row in recent_rows:
            recent_analyses.append({
                "id": row["id"],
                "original_filename": row["original_filename"],
                "milkfish_count": row["milkfish_count"],
                "model_name": row["model_name"],
                "confidence_threshold": (
                    float(row["confidence_threshold"])
                    if row["confidence_threshold"] is not None
                    else None
                ),
                "density_method": row["density_method"],
                "measurement_value": (
                    float(row["measurement_value"])
                    if row["measurement_value"] is not None
                    else None
                ),
                "estimated_density": (
                    float(row["estimated_density"])
                    if row["estimated_density"] is not None
                    else None
                ),
                "created_at": (
                    row["created_at"].isoformat()
                    if row["created_at"]
                    else None
                ),
            })

        return {
            "success": True,
            "statistics": {
                "images_uploaded": total_analyses,
                "completed_analyses": total_analyses,
                "pending_analyses": 0,
            },
            "recent_analyses": recent_analyses,
        }

    except SQLAlchemyError as exc:
        print(f"USER DASHBOARD ERROR: {exc}")

        raise HTTPException(
            status_code=500,
            detail="Unable to retrieve dashboard information.",
        ) from exc



# =========================================================
# USER ANALYSIS HISTORY API
# =========================================================

@app.get("/api/user/analysis-history")
def get_user_analysis_history(
    limit: int = 50,
    offset: int = 0,
    current_user: dict = Depends(get_current_user),
):
    user_id = current_user["id"]

    if limit < 1 or limit > 100:
        raise HTTPException(
            status_code=400,
            detail="Limit must be between 1 and 100.",
        )

    if offset < 0:
        raise HTTPException(
            status_code=400,
            detail="Offset cannot be negative.",
        )

    try:
        with engine.connect() as connection:

            total = connection.execute(
                text("""
                    SELECT COUNT(*)
                    FROM public.analysis_history
                    WHERE user_id = :user_id
                """),
                {"user_id": user_id},
            ).scalar_one()

            rows = connection.execute(
                text("""
                    
SELECT
    id,
    original_filename,
    milkfish_count,
    image_width,
    image_height,
    model_name,
    confidence_threshold,
    density_method,
    measurement_value,
    estimated_density,
    created_at

                    FROM public.analysis_history
                    WHERE user_id = :user_id
                    ORDER BY created_at DESC
                    LIMIT :limit
                    OFFSET :offset
                """),
                {
                    "user_id": user_id,
                    "limit": limit,
                    "offset": offset,
                },
            ).mappings().all()

        analyses = []

        for row in rows:
            analyses.append({
                "id": row["id"],
                "original_filename": row["original_filename"],
                "milkfish_count": row["milkfish_count"],
                "image_width": row["image_width"],
                "image_height": row["image_height"],
                "model_name": row["model_name"],
                "confidence_threshold": (
                    float(row["confidence_threshold"])
                    if row["confidence_threshold"] is not None
                    else None
                ),
                "density_method": row["density_method"],

"measurement_value": (
    float(row["measurement_value"])
    if row["measurement_value"] is not None
    else None
),

"estimated_density": (
    float(row["estimated_density"])
    if row["estimated_density"] is not None
    else None
),
                "created_at": (
                    row["created_at"].isoformat()
                    if row["created_at"]
                    else None
                ),
            })

        return {
            "success": True,
            "total": total,
            "limit": limit,
            "offset": offset,
            "analyses": analyses,
        }

    except SQLAlchemyError as exc:
        print(f"USER HISTORY ERROR: {exc}")

        raise HTTPException(
            status_code=500,
            detail="Unable to retrieve analysis history.",
        ) from exc


@app.get("/api/admin/activity-logs")
def get_admin_activity_logs(
    limit: int = 100,
    offset: int = 0,
    admin: dict = Depends(require_admin),
):
    if limit < 1 or limit > 500:
        raise HTTPException(
            status_code=400,
            detail="Limit must be between 1 and 500.",
        )

    if offset < 0:
        raise HTTPException(
            status_code=400,
            detail="Offset cannot be negative.",
        )

    try:
        with engine.connect() as connection:
            total = connection.execute(
                text("""
                    SELECT COUNT(*)
                    FROM public.activity_logs
                """)
            ).scalar_one()

            rows = connection.execute(
                text("""
                    SELECT
                        al.id,
                        al.user_id,
                        COALESCE(u.full_name, 'Deleted User') AS user_name,
                        u.email AS user_email,
                        al.action,
                        al.description,
                        al.ip_address,
                        al.created_at
                    FROM public.activity_logs al
                    LEFT JOIN public.users u
                        ON u.id = al.user_id
                    ORDER BY al.created_at DESC
                    LIMIT :limit
                    OFFSET :offset
                """),
                {
                    "limit": limit,
                    "offset": offset,
                },
            ).mappings().all()

        logs = []

        for row in rows:
            logs.append({
                "id": row["id"],
                "user_id": row["user_id"],
                "user_name": row["user_name"],
                "user_email": row["user_email"],
                "action": row["action"],
                "description": row["description"],
                "ip_address": row["ip_address"],
                "created_at": (
                    row["created_at"].isoformat()
                    if row["created_at"]
                    else None
                ),
            })

        return {
            "success": True,
            "total": total,
            "logs": logs,
        }

    except SQLAlchemyError as exc:
        print(
            f"ACTIVITY LOG RETRIEVAL ERROR: "
            f"{type(exc).__name__}: {exc}"
        )

        raise HTTPException(
            status_code=500,
            detail="Unable to retrieve activity logs.",
        ) from exc

# ============================================================
# ACTIVITY LOG HELPER
# ============================================================

def log_activity(
    action: str,
    description: str,
    user_id: int = None,
    ip_address: str = None,
):
    try:
        with engine.begin() as connection:
            connection.execute(
                text("""
                    INSERT INTO public.activity_logs
                    (user_id, action, description, ip_address)
                    VALUES (
                        :user_id,
                        :action,
                        :description,
                        :ip_address
                    )
                """),
                {
                    "user_id": user_id,
                    "action": action,
                    "description": description,
                    "ip_address": ip_address,
                },
            )

    except SQLAlchemyError as exc:
        print(f"ACTIVITY LOG ERROR: {exc}")



# =========================================================
# YOLO MODEL LOADING
# =========================================================

def get_yolo_model():
    global yolo_model

    with model_lock:
        if yolo_model is None:
            if not MODEL_PATH.exists():
                raise RuntimeError(
                    f"YOLO model not found: {MODEL_PATH}"
                )

            yolo_model = YOLO(str(MODEL_PATH))

        return yolo_model


# =========================================================
# EMAIL CONFIGURATION
# =========================================================


def send_otp_email(
    recipient: str,
    otp: str,
    purpose: str = "registration",
) -> None:

    host = os.getenv("SMTP_HOST", "smtp.gmail.com")
    port = int(os.getenv("SMTP_PORT", "587"))

    username = os.getenv("SMTP_USERNAME")
    app_password = os.getenv("SMTP_PASSWORD")

    from_email = os.getenv("SMTP_FROM_EMAIL") or username
    from_name = os.getenv("SMTP_FROM_NAME", "FryCount Security")

    if not all([username, app_password, from_email]):
        raise RuntimeError(
            "Gmail SMTP settings are incomplete in backend/.env"
        )

    subject_by_purpose = {
        "registration": "Verify your FryCount email",
        "login": "Your FryCount login verification code",
        "password_reset": "Your FryCount password reset code",
        "forgot_password": "Your FryCount account recovery code",
    }

    subject = subject_by_purpose.get(
        purpose,
        "Your FryCount verification code",
    )

    message = EmailMessage()
    message["Subject"] = subject
    message["From"] = f"{from_name} <{from_email}>"
    message["To"] = recipient

    message.set_content(
        f"""Hello,

Your FryCount verification code is: {otp}

This code expires in {OTP_EXPIRY_MINUTES} minutes
and can only be used once.

Do not share this code with anyone.

If you did not request this code, you can ignore this email.

FryCount Security
"""
    )

    with smtplib.SMTP(host, port, timeout=20) as smtp:
        smtp.ehlo()
        smtp.starttls()
        smtp.ehlo()
        smtp.login(username, app_password.replace(" ", ""))
        smtp.send_message(message)




def send_password_change_email(
    recipient: str,
) -> None:

    host = os.getenv("SMTP_HOST", "smtp.gmail.com")
    port = int(os.getenv("SMTP_PORT", "587"))

    username = os.getenv("SMTP_USERNAME")
    app_password = os.getenv("SMTP_PASSWORD")

    from_email = os.getenv("SMTP_FROM_EMAIL") or username
    from_name = os.getenv("SMTP_FROM_NAME", "FryCount Security")

    if not all([username, app_password, from_email]):
        raise RuntimeError(
            "Gmail SMTP settings are incomplete in backend/.env"
        )

    message = EmailMessage()
    message["Subject"] = "Your FryCount password was changed"
    message["From"] = f"{from_name} <{from_email}>"
    message["To"] = recipient

    changed_at = datetime.now(timezone.utc).strftime(
        "%B %d, %Y at %H:%M UTC"
    )

    message.set_content(
        f"""Hello,

This is a security notification to inform you that
the password associated with your FryCount account
was successfully changed.

Date and time: {changed_at}

If you made this change, no further action is needed.

If you did not change your password, please contact
the FryCount administrator immediately to secure
your account.

FryCount Security
"""
    )

    with smtplib.SMTP(host, port, timeout=20) as smtp:
        smtp.ehlo()
        smtp.starttls()
        smtp.ehlo()
        smtp.login(username, app_password.replace(" ", ""))
        smtp.send_message(message)





# =========================================================
# OTP GENERATION
# =========================================================

def create_otp(connection, user_id: int, purpose: str) -> str:

    otp = f"{secrets.randbelow(1_000_000):06d}"
    otp_hash = password_hasher.hash(otp)

    expires_at = datetime.now(timezone.utc) + timedelta(
        minutes=OTP_EXPIRY_MINUTES
    )

    connection.execute(
        text("""
            UPDATE email_otps
            SET used_at = CURRENT_TIMESTAMP
            WHERE user_id = :user_id
              AND purpose = :purpose
              AND used_at IS NULL
        """),
        {
            "user_id": user_id,
            "purpose": purpose,
        },
    )

    connection.execute(
        text("""
            INSERT INTO email_otps (
                user_id,
                purpose,
                otp_hash,
                expires_at,
                attempts,
                max_attempts
            )
            VALUES (
                :user_id,
                :purpose,
                :otp_hash,
                :expires_at,
                0,
                :max_attempts
            )
        """),
        {
            "user_id": user_id,
            "purpose": purpose,
            "otp_hash": otp_hash,
            "expires_at": expires_at,
            "max_attempts": OTP_MAX_ATTEMPTS,
        },
    )

    return otp

# =========================================================
# ADMIN AUTHENTICATION TEST ENDPOINT
# =========================================================

@app.get("/api/admin/verify")
def verify_admin_access(
    admin: dict = Depends(require_admin),
):
    return {
        "success": True,
        "message": "Administrator access verified.",
        "admin": {
            "id": admin["id"],
            "full_name": admin["full_name"],
            "email": admin["email"],
            "role": admin["role"],
        },
    }


@app.get("/api/admin/statistics")
def get_admin_statistics(
    admin: dict = Depends(require_admin),
):
    try:
        with engine.connect() as connection:

            user_stats = connection.execute(
                text("""
                    SELECT
                        COUNT(*) AS total_users,
                        COUNT(*) FILTER (
                            WHERE LOWER(role) = 'farmer'
                        ) AS total_farmers,
                        COUNT(*) FILTER (
                            WHERE LOWER(role) = 'admin'
                        ) AS total_admins,
                        COUNT(*) FILTER (
                            WHERE is_active = TRUE
                        ) AS active_users
                    FROM users
                """)
            ).mappings().one()

            analysis_stats = connection.execute(
                text("""
                    SELECT
                        COUNT(*) AS total_analyses,
                        COALESCE(
                            SUM(milkfish_count), 0
                        ) AS total_detected_milkfish
                    FROM analysis_history
                """)
            ).mappings().one()

        return {
            "success": True,
            "system_status": "Online",
            "total_users": int(user_stats["total_users"]),
            "total_farmers": int(user_stats["total_farmers"]),
            "total_admins": int(user_stats["total_admins"]),
            "active_users": int(user_stats["active_users"]),
            "total_analyses": int(
                analysis_stats["total_analyses"]
            ),
            "total_detected_milkfish": int(
                analysis_stats["total_detected_milkfish"]
            ),
        }

    except SQLAlchemyError as exc:
        print(f"ADMIN STATISTICS ERROR: {exc}")

        raise HTTPException(
            status_code=500,
            detail="Unable to retrieve admin statistics.",
        ) from exc





@app.get("/api/admin/users")
def get_admin_users(
    search: str | None = None,
    role: str | None = None,
    is_active: bool | None = None,
    limit: int = 100,
    offset: int = 0,
    admin: dict = Depends(require_admin),
):
    try:
        search = search.strip() if search and search.strip() else None
        role = role.strip().lower() if role and role.strip() else None

        if role and role not in ("farmer", "admin"):
            raise HTTPException(
                status_code=400,
                detail="Role must be farmer or admin.",
            )

        limit = max(1, min(limit, 100))
        offset = max(0, offset)

        conditions = []
        parameters = {
            "limit": limit,
            "offset": offset,
        }

        if search:
            conditions.append("""
                (
                    full_name ILIKE :search_pattern
                    OR email ILIKE :search_pattern
                    OR COALESCE(phone_number, '') ILIKE :search_pattern
                )
            """)
            parameters["search_pattern"] = f"%{search}%"

        if role:
            conditions.append("LOWER(role) = :role")
            parameters["role"] = role

        if is_active is not None:
            conditions.append("is_active = :is_active")
            parameters["is_active"] = is_active

        where_clause = (
            "WHERE " + " AND ".join(conditions)
            if conditions
            else ""
        )

        with engine.connect() as connection:
            total = connection.execute(
                text(f"""
                    SELECT COUNT(*)
                    FROM users
                    {where_clause}
                """),
                parameters,
            ).scalar_one()

            result = connection.execute(
                text(f"""
                    SELECT
                        id,
                        full_name,
                        email,
                        phone_number,
                        role,
                        is_active,
                        email_verified,
                        created_at
                    FROM users
                    {where_clause}
                    ORDER BY created_at DESC, id DESC
                    LIMIT :limit
                    OFFSET :offset
                """),
                parameters,
            ).mappings().all()

        users = [
            {
                "id": user["id"],
                "full_name": user["full_name"],
                "email": user["email"],
                "phone_number": user["phone_number"],
                "role": user["role"],
                "is_active": user["is_active"],
                "email_verified": user["email_verified"],
                "created_at": (
                    user["created_at"].isoformat()
                    if user["created_at"]
                    else None
                ),
            }
            for user in result
        ]

        return {
            "success": True,
            "total": total,
            "limit": limit,
            "offset": offset,
            "users": users,
        }

    except HTTPException:
        raise

    except SQLAlchemyError as exc:
        print(f"ADMIN USERS ERROR: {type(exc).__name__}: {exc}")

        raise HTTPException(
            status_code=500,
            detail="Unable to retrieve registered users.",
        ) from exc


# =========================================================
# GENERAL ENDPOINTS
# =========================================================



# =========================================================
# ADMIN - ACTIVATE / DEACTIVATE USER ACCOUNT
# =========================================================

@app.put("/api/admin/users/{user_id}/status")
def update_admin_user_status(
    user_id: int,
    data: UpdateUserStatusRequest,
    admin: dict = Depends(require_admin),
):
    try:
        with engine.begin() as connection:

            # Prevent an administrator from deactivating their own account.
            if user_id == admin["id"] and data.is_active is False:
                raise HTTPException(
                    status_code=400,
                    detail="You cannot deactivate your own administrator account.",
                )

            # Retrieve and lock the target account.
            target_user = connection.execute(
                text("""
                    SELECT id, full_name, email, role, is_active
                    FROM users
                    WHERE id = :user_id
                    FOR UPDATE
                """),
                {"user_id": user_id},
            ).mappings().first()

            if target_user is None:
                raise HTTPException(
                    status_code=404,
                    detail="User account not found.",
                )

            # Prevent deactivating the last active administrator.
            if (
                str(target_user["role"]).lower() == "admin"
                and target_user["is_active"] is True
                and data.is_active is False
            ):
                active_admins = connection.execute(
                    text("""
                        SELECT COUNT(*)
                        FROM users
                        WHERE LOWER(role) = 'admin'
                          AND is_active = TRUE
                    """)
                ).scalar_one()

                if active_admins <= 1:
                    raise HTTPException(
                        status_code=400,
                        detail="Cannot deactivate the last active administrator.",
                    )

            # Update account status.
            updated_user = connection.execute(
                text("""
                    UPDATE users
                    SET is_active = :is_active
                    WHERE id = :user_id
                    RETURNING id, full_name, email, role, is_active
                """),
                {
                    "user_id": user_id,
                    "is_active": data.is_active,
                },
            ).mappings().one()

            return {
                "success": True,
                "message": (
                    "User account activated successfully."
                    if data.is_active
                    else "User account deactivated successfully."
                ),
                "user": {
                    "id": updated_user["id"],
                    "full_name": updated_user["full_name"],
                    "email": updated_user["email"],
                    "role": updated_user["role"],
                    "is_active": updated_user["is_active"],
                },
            }

    except HTTPException:
        raise

    except SQLAlchemyError as exc:
        print(f"UPDATE USER STATUS ERROR: {type(exc).__name__}: {exc}")

        raise HTTPException(
            status_code=500,
            detail="Unable to update user account status.",
        ) from exc


@app.get("/")
def home():
    return {
        "message": "Welcome to FryCount API",
        "status": "running",
    }


@app.get("/api/health")
def health_check():
    return {
        "status": "ok",
        "service": "FryCount API",
    }


@app.get("/api/db-check")
def database_check():

    try:
        with engine.connect() as connection:
            connection.execute(text("SELECT 1"))

        return {
            "status": "connected",
            "database": "frycount_db",
        }

    except SQLAlchemyError as exc:
        raise HTTPException(
            status_code=503,
            detail="Database connection failed. Check backend configuration.",
        ) from exc


# =========================================================
# REGISTRATION WITH PRIVACY CONSENT AND EMAIL OTP
# =========================================================

@app.post(
    "/api/auth/register",
    status_code=status.HTTP_201_CREATED,
)





def register_user(data: RegisterRequest):

    first_name = data.first_name.strip()
    middle_name = (
        data.middle_name.strip()
        if data.middle_name and data.middle_name.strip()
        else None
    )
    family_name = data.family_name.strip()
    name_extension = (
        data.name_extension.strip()
        if data.name_extension and data.name_extension.strip()
        else None
    )

    full_name = " ".join(
        part for part in [
            first_name,
            middle_name,
            family_name,
            name_extension
        ]
        if part
    )

    email = str(data.email).strip().lower()
    username = data.username.strip()

    phone_number = (
        data.phone_number.strip()
        if data.phone_number and data.phone_number.strip()
        else None
    )

    # Evaluation Survey - Position / Role
    position_roles = data.position_roles
    position_other = (
        data.position_other.strip()
        if data.position_other and data.position_other.strip()
        else None
    )

    password = data.password

    if (
        len(password) < 8
        or len(password) > 64
        or not re.search(r"[A-Z]", password)
        or not re.search(r"[a-z]", password)
        or not re.search(r"[0-9]", password)
        or not re.search(r"[^A-Za-z0-9]", password)
    ):
        raise HTTPException(
            status_code=422,
            detail="Password must contain 8-64 characters, including uppercase, lowercase, number, and special character."
        )

    if data.privacy_consent is not True:
        raise HTTPException(
            status_code=422,
            detail="You must accept the Privacy Policy."
        )

    if data.birthdate >= date.today():
        raise HTTPException(
            status_code=422,
            detail="Birthdate must be earlier than today."
        )

    question_ids = [
        data.security_question_1_id,
        data.security_question_2_id,
        data.security_question_3_id,
    ]

    if len(set(question_ids)) != 3:
        raise HTTPException(
            status_code=422,
            detail="Please select three different security questions."
        )

    answers = [
        data.security_answer_1.strip().lower(),
        data.security_answer_2.strip().lower(),
        data.security_answer_3.strip().lower(),
    ]

    if any(not answer for answer in answers):
        raise HTTPException(
            status_code=422,
            detail="All three security answers are required."
        )

    password_hash = password_hasher.hash(password)
    answer_hashes = [
        password_hasher.hash(answer)
        for answer in answers
    ]

    try:
        with engine.begin() as connection:

            registration_setting = connection.execute(
                text("""
                    SELECT allow_registration
                    FROM public.frycount_system_settings
                    WHERE id = 1
                """)
            ).mappings().first()

            if registration_setting is None:
                raise HTTPException(
                    status_code=503,
                    detail="Registration is temporarily unavailable."
                )

            if not registration_setting["allow_registration"]:
                raise HTTPException(
                    status_code=403,
                    detail="Registration is currently disabled by the administrator."
                )

            existing_account = connection.execute(
                text("""
                    SELECT id
                    FROM public.users
                    WHERE LOWER(email) = :email
                       OR LOWER(username) = LOWER(:username)
                    LIMIT 1
                """),
                {
                    "email": email,
                    "username": username,
                },
            ).first()

            if existing_account:
                raise HTTPException(
                    status_code=409,
                    detail="This email or username is already registered."
                )

            valid_questions = connection.execute(
                text("""
                    SELECT id
                    FROM public.security_questions
                    WHERE id IN (:q1, :q2, :q3)
                      AND is_active = TRUE
                """),
                {
                    "q1": question_ids[0],
                    "q2": question_ids[1],
                    "q3": question_ids[2],
                },
            ).scalars().all()

            if len(valid_questions) != 3:
                raise HTTPException(
                    status_code=422,
                    detail="One or more selected security questions are invalid."
                )

            result = connection.execute(
                text("""
                    INSERT INTO public.users (
                        full_name,
                        first_name,
                        middle_name,
                        family_name,
                        name_extension,
                        birthdate,
                        username,
                        email,
                        phone_number,
                        position_roles,
                        position_other,
                        password_hash,
                        role,
                        email_verified
                    )
                    VALUES (
                        :full_name,
                        :first_name,
                        :middle_name,
                        :family_name,
                        :name_extension,
                        :birthdate,
                        :username,
                        :email,
                        :phone_number,
                        :position_roles,
                        :position_other,
                        :password_hash,
                        'farmer',
                        FALSE
                    )
                    RETURNING id, full_name, email, username
                """),
                {
                    "full_name": full_name,
                    "first_name": first_name,
                    "middle_name": middle_name,
                    "family_name": family_name,
                    "name_extension": name_extension,
                    "birthdate": data.birthdate,
                    "username": username,
                    "email": email,
                    "phone_number": phone_number,
                    "position_roles": position_roles,
                    "position_other": position_other,
                    "password_hash": password_hash,
                },
            )

            user = result.mappings().one()

            # Save initial password hash in password history
            connection.execute(
                text("""
                    INSERT INTO public.password_history (
                        user_id,
                        password_hash
                    )
                    VALUES (
                        :user_id,
                        :password_hash
                    )
                """),
                {
                    "user_id": user["id"],
                    "password_hash": password_hash,
                },
            )

            # Save privacy consent
            connection.execute(
                text("""
                    INSERT INTO public.privacy_consents (
                        user_id,
                        policy_version,
                        consent_given
                    )
                    VALUES (
                        :user_id,
                        :policy_version,
                        TRUE
                    )
                """),
                {
                    "user_id": user["id"],
                    "policy_version": PRIVACY_POLICY_VERSION,
                },
            )

            # Save security question answers
            for question_id, answer_hash in zip(
                question_ids,
                answer_hashes
            ):
                connection.execute(
                    text("""
                        INSERT INTO public.user_security_answers (
                            user_id,
                            question_id,
                            answer_hash
                        )
                        VALUES (
                            :user_id,
                            :question_id,
                            :answer_hash
                        )
                    """),
                    {
                        "user_id": user["id"],
                        "question_id": question_id,
                        "answer_hash": answer_hash,
                    },
                )

            # Create registration OTP
            otp = create_otp(
                connection,
                user["id"],
                "registration"
            )

        # Send registration OTP
        try:
            send_otp_email(
                email,
                otp,
                "registration"
            )
        except (
            OSError,
            smtplib.SMTPException,
            RuntimeError,
            ValueError
        ) as exc:
            raise HTTPException(
                status_code=503,
                detail="Your account was created but the verification email could not be sent. Request a new verification code."
            ) from exc

        return {
            "message": "Registration started. Check your email for the OTP.",
            "email": email,
            "verification_required": True,
            "privacy_consent_recorded": True,
            "privacy_policy_version": PRIVACY_POLICY_VERSION,
        }

    except IntegrityError as exc:
        error_text = str(exc.orig).lower()

        if "username" in error_text:
            raise HTTPException(
                status_code=409,
                detail="This username is already registered."
            ) from exc

        if "email" in error_text or "unique" in error_text:
            raise HTTPException(
                status_code=409,
                detail="An account with this email already exists."
            ) from exc

        raise HTTPException(
            status_code=500,
            detail="Could not create the account. Check the database table columns."
        ) from exc

    except HTTPException:
        raise

    except SQLAlchemyError as exc:
        print(
            "REGISTRATION DATABASE ERROR:",
            type(exc).__name__,
            str(exc)
        )

        raise HTTPException(
            status_code=500,
            detail="Could not save the account. Check the database configuration."
        ) from exc




# =========================================================
# FORGOT PASSWORD - VERIFY SECURITY QUESTIONS
# =========================================================


@app.post("/api/auth/forgot-password/verify-security")
def verify_forgot_password_security(
    data: ForgotPasswordSecurityVerifyRequest,
):
    challenge_token_hash = hashlib.sha256(
        data.challenge_token.encode("utf-8")
    ).hexdigest()

    reset_token = None
    verification_failed = False

    try:
        with engine.begin() as connection:

            session = connection.execute(
                text("""
                    SELECT
                        id,
                        user_id,
                        security_attempts,
                        security_verified_at,
                        reset_token_hash
                    FROM public.password_reset_sessions
                    WHERE challenge_token_hash = :token_hash
                    FOR UPDATE
                """),
                {"token_hash": challenge_token_hash},
            ).mappings().first()

            if not session or not session["user_id"]:
                raise HTTPException(
                    status_code=400,
                    detail="Invalid password recovery session.",
                )

            if session["security_verified_at"] is not None:
                raise HTTPException(
                    status_code=400,
                    detail="Security questions have already been verified.",
                )

            if session["security_attempts"] >= 2:
                raise HTTPException(
                    status_code=429,
                    detail="Maximum attempts reached. Restart password recovery.",
                )

            saved_answers = connection.execute(
                text("""
                    SELECT question_id, answer_hash
                    FROM public.user_security_answers
                    WHERE user_id = :user_id
                """),
                {"user_id": session["user_id"]},
            ).mappings().all()

            submitted_answers = {
                item.question_id: item.answer.strip().lower()
                for item in data.answers
            }

            saved_answer_map = {
                row["question_id"]: row["answer_hash"]
                for row in saved_answers
            }

            answers_match = (
                len(saved_answer_map) == 3
                and len(submitted_answers) == 3
                and set(submitted_answers.keys())
                == set(saved_answer_map.keys())
            )

            if answers_match:
                for question_id, answer in submitted_answers.items():
                    try:
                        if not password_hasher.verify(
                            answer,
                            saved_answer_map[question_id],
                        ):
                            answers_match = False
                            break
                    except Exception:
                        answers_match = False
                        break

            if not answers_match:
                connection.execute(
                    text("""
                        UPDATE public.password_reset_sessions
                        SET security_attempts = security_attempts + 1
                        WHERE id = :session_id
                    """),
                    {"session_id": session["id"]},
                )

                verification_failed = True

            else:
                reset_token = secrets.token_urlsafe(32)

                reset_token_hash = hashlib.sha256(
                    reset_token.encode("utf-8")
                ).hexdigest()

                reset_expires_at = (
                    datetime.now(timezone.utc) + timedelta(minutes=10)
                )

                connection.execute(
                    text("""
                        UPDATE public.password_reset_sessions
                        SET
                            security_verified_at = CURRENT_TIMESTAMP,
                            reset_token_hash = :reset_token_hash,
                            reset_expires_at = :reset_expires_at
                        WHERE id = :session_id
                    """),
                    {
                        "reset_token_hash": reset_token_hash,
                        "reset_expires_at": reset_expires_at,
                        "session_id": session["id"],
                    },
                )

        if verification_failed:
            raise HTTPException(
                status_code=400,
                detail="Incorrect security answers. You have limited attempts.",
            )

        return {
            "message": "Security questions verified successfully.",
            "reset_token": reset_token,
            "expires_in_seconds": 600,
        }

    except HTTPException:
        raise

    except Exception as exc:
        print(
            "Forgot password security verification error:",
            type(exc).__name__,
            str(exc),
        )

        raise HTTPException(
            status_code=500,
            detail="Unable to verify security answers. Please try again.",
        )





# =========================================================
# FORGOT PASSWORD - REQUEST OTP
# =========================================================

@app.post("/api/auth/forgot-password/request-otp")
def request_forgot_password_otp(
    data: ForgotPasswordOTPRequest,
):
    reset_token_hash = hashlib.sha256(
        data.reset_token.encode("utf-8")
    ).hexdigest()

    try:
        with engine.begin() as connection:

            session = connection.execute(
                text("""
                    SELECT
                        id,
                        user_id,
                        security_verified_at,
                        reset_expires_at
                    FROM public.password_reset_sessions
                    WHERE reset_token_hash = :token_hash
                    FOR UPDATE
                """),
                {"token_hash": reset_token_hash},
            ).mappings().first()

            if not session or not session["user_id"]:
                raise HTTPException(
                    status_code=400,
                    detail="Invalid password recovery session.",
                )

            if (
                session["security_verified_at"] is None
                or session["reset_expires_at"] is None
                or session["reset_expires_at"] <= datetime.now(timezone.utc)
            ):
                raise HTTPException(
                    status_code=400,
                    detail="Password recovery session expired. Start again.",
                )

            user = connection.execute(
                text("""
                    SELECT email
                    FROM public.users
                    WHERE id = :user_id
                      AND is_active = TRUE
                      AND email_verified = TRUE
                """),
                {"user_id": session["user_id"]},
            ).mappings().first()

            if not user:
                raise HTTPException(
                    status_code=400,
                    detail="Unable to send recovery code.",
                )

            otp = create_otp(
                connection,
                int(session["user_id"]),
                "forgot_password",
            )

            recipient_email = str(user["email"])

        send_otp_email(
            recipient_email,
            otp,
            purpose="forgot_password",
        )

        return {
            "message": "Recovery OTP sent to your registered email.",
            "expires_in_seconds": OTP_EXPIRY_MINUTES * 60,
            "max_attempts": OTP_MAX_ATTEMPTS,
        }

    except HTTPException:
        raise

    except Exception as exc:
        print(
            "Forgot password OTP sending error:",
            type(exc).__name__,
            str(exc),
        )

        raise HTTPException(
            status_code=500,
            detail="Unable to send recovery OTP. Please try again.",
        )





# =========================================================
# FORGOT PASSWORD - VERIFY OTP
# =========================================================


@app.post("/api/auth/forgot-password/verify-otp")
def verify_forgot_password_otp(
    data: ForgotPasswordOTPVerifyRequest,
):
    reset_token_hash = hashlib.sha256(
        data.reset_token.encode("utf-8")
    ).hexdigest()

    verification_failed = False
    otp_expired = False

    try:
        with engine.begin() as connection:

            session = connection.execute(
                text("""
                    SELECT
                        id,
                        user_id,
                        reset_expires_at,
                        otp_verified_at
                    FROM public.password_reset_sessions
                    WHERE reset_token_hash = :token_hash
                    FOR UPDATE
                """),
                {"token_hash": reset_token_hash},
            ).mappings().first()

            if not session or not session["user_id"]:
                raise HTTPException(
                    status_code=400,
                    detail="Invalid password recovery session.",
                )

            if (
                session["reset_expires_at"] is None
                or session["reset_expires_at"] <= datetime.now(timezone.utc)
            ):
                raise HTTPException(
                    status_code=400,
                    detail="Password recovery session expired. Start again.",
                )

            if session["otp_verified_at"] is not None:
                raise HTTPException(
                    status_code=400,
                    detail="OTP has already been verified.",
                )

            otp_record = connection.execute(
                text("""
                    SELECT
                        id,
                        otp_hash,
                        expires_at,
                        attempts,
                        max_attempts,
                        used_at
                    FROM public.email_otps
                    WHERE user_id = :user_id
                      AND purpose = 'forgot_password'
                    ORDER BY created_at DESC
                    LIMIT 1
                    FOR UPDATE
                """),
                {"user_id": session["user_id"]},
            ).mappings().first()

            if not otp_record or otp_record["used_at"] is not None:
                raise HTTPException(
                    status_code=400,
                    detail="Invalid or already used OTP.",
                )

            now = datetime.now(timezone.utc)

            if (
                otp_record["expires_at"] is None
                or otp_record["expires_at"] <= now
            ):
                connection.execute(
                    text("""
                        UPDATE public.email_otps
                        SET used_at = CURRENT_TIMESTAMP
                        WHERE id = :otp_id
                    """),
                    {"otp_id": otp_record["id"]},
                )
                otp_expired = True

            elif otp_record["attempts"] >= otp_record["max_attempts"]:
                raise HTTPException(
                    status_code=429,
                    detail="Maximum OTP attempts reached. Request a new code.",
                )

            else:
                try:
                    otp_matches = password_hasher.verify(
                        data.otp,
                        otp_record["otp_hash"],
                    )
                except Exception:
                    otp_matches = False

                if not otp_matches:
                    new_attempts = otp_record["attempts"] + 1

                    connection.execute(
                        text("""
                            UPDATE public.email_otps
                            SET
                                attempts = :attempts,
                                used_at = CASE
                                    WHEN :attempts >= max_attempts
                                    THEN CURRENT_TIMESTAMP
                                    ELSE used_at
                                END
                            WHERE id = :otp_id
                        """),
                        {
                            "attempts": new_attempts,
                            "otp_id": otp_record["id"],
                        },
                    )

                    verification_failed = True

                else:
                    connection.execute(
                        text("""
                            UPDATE public.email_otps
                            SET used_at = CURRENT_TIMESTAMP
                            WHERE id = :otp_id
                        """),
                        {"otp_id": otp_record["id"]},
                    )

                    connection.execute(
                        text("""
                            UPDATE public.password_reset_sessions
                            SET otp_verified_at = CURRENT_TIMESTAMP
                            WHERE id = :session_id
                        """),
                        {"session_id": session["id"]},
                    )

        if otp_expired:
            raise HTTPException(
                status_code=400,
                detail="OTP expired. Request a new code.",
            )

        if verification_failed:
            raise HTTPException(
                status_code=400,
                detail="Incorrect OTP. Check your code and try again.",
            )

        return {
            "message": "OTP verified successfully. You may now reset your password.",
            "reset_token": data.reset_token,
            "next_step": "reset_password",
        }

    except HTTPException:
        raise

    except Exception as exc:
        print(
            "Forgot password OTP verification error:",
            type(exc).__name__,
            str(exc),
        )

        raise HTTPException(
            status_code=500,
            detail="Unable to verify OTP. Please try again.",
        )





# =========================================================
# FORGOT PASSWORD - RESET PASSWORD
# =========================================================

@app.post("/api/auth/forgot-password/reset")
def reset_forgot_password(
    data: ForgotPasswordResetRequest,
):
    reset_token_hash = hashlib.sha256(
        data.reset_token.encode("utf-8")
    ).hexdigest()

    result_status = "invalid"
    recipient_email = None
    reset_user_id = None

    try:
        with engine.begin() as connection:

            session = connection.execute(
                text("""
                    SELECT
                        id,
                        user_id,
                        otp_verified_at,
                        reset_expires_at
                    FROM public.password_reset_sessions
                    WHERE reset_token_hash = :token_hash
                    FOR UPDATE
                """),
                {"token_hash": reset_token_hash},
            ).mappings().first()

            if not session or not session["user_id"]:
                raise HTTPException(
                    status_code=400,
                    detail="Invalid password recovery session.",
                )

            if (
                session["otp_verified_at"] is None
                or session["reset_expires_at"] is None
                or session["reset_expires_at"] <= datetime.now(timezone.utc)
            ):
                raise HTTPException(
                    status_code=400,
                    detail="Password recovery session expired or OTP not verified.",
                )

            new_password = data.new_password

            # Validate password strength
            if (
                len(new_password) < 8
                or len(new_password) > 64
                or not re.search(r"[A-Z]", new_password)
                or not re.search(r"[a-z]", new_password)
                or not re.search(r"[0-9]", new_password)
                or not re.search(r"[^A-Za-z0-9]", new_password)
            ):
                result_status = "weak_password"

            else:
                reset_user_id = int(session["user_id"])

                # Get current password hash and email
                user_row = connection.execute(
                    text("""
                        SELECT
                            password_hash,
                            email
                        FROM public.users
                        WHERE id = :user_id
                          AND is_active = TRUE
                          AND email_verified = TRUE
                        FOR UPDATE
                    """),
                    {"user_id": reset_user_id},
                ).mappings().first()

                if user_row is None:
                    raise HTTPException(
                        status_code=404,
                        detail="Account not found.",
                    )

                recipient_email = user_row["email"]

                # Get latest 3 password history records
                history_rows = connection.execute(
                    text("""
                        SELECT password_hash
                        FROM public.password_history
                        WHERE user_id = :user_id
                        ORDER BY created_at DESC, id DESC
                        LIMIT 3
                    """),
                    {"user_id": reset_user_id},
                ).mappings().all()

                # Include current password
                previous_hashes = [
                    user_row["password_hash"]
                ]

                previous_hashes.extend(
                    row["password_hash"]
                    for row in history_rows
                )

                # Prevent password reuse
                password_reused = False

                for old_hash in previous_hashes:
                    try:
                        if password_hasher.verify(
                            old_hash,
                            new_password,
                        ):
                            password_reused = True
                            break
                    except Exception:
                        continue

                if password_reused:
                    result_status = "reused_password"

                else:
                    # Hash new password
                    new_password_hash = password_hasher.hash(
                        new_password
                    )

                    # Update account password
                    connection.execute(
                        text("""
                            UPDATE public.users
                            SET password_hash = :password_hash
                            WHERE id = :user_id
                        """),
                        {
                            "password_hash": new_password_hash,
                            "user_id": reset_user_id,
                        },
                    )

                    # Save new password history
                    connection.execute(
                        text("""
                            INSERT INTO public.password_history (
                                user_id,
                                password_hash
                            )
                            VALUES (
                                :user_id,
                                :password_hash
                            )
                        """),
                        {
                            "user_id": reset_user_id,
                            "password_hash": new_password_hash,
                        },
                    )

                    # Keep only latest 3 history records
                    connection.execute(
                        text("""
                            DELETE FROM public.password_history
                            WHERE user_id = :user_id
                              AND id NOT IN (
                                  SELECT id
                                  FROM public.password_history
                                  WHERE user_id = :user_id
                                  ORDER BY created_at DESC, id DESC
                                  LIMIT 3
                              )
                        """),
                        {"user_id": reset_user_id},
                    )

                    # Invalidate recovery token after successful reset
                    connection.execute(
                        text("""
                            UPDATE public.password_reset_sessions
                            SET
                                reset_token_hash = NULL,
                                reset_expires_at = NULL
                            WHERE id = :session_id
                        """),
                        {"session_id": session["id"]},
                    )

                    result_status = "success"

    except HTTPException:
        raise

    except SQLAlchemyError as exc:
        print(
            "FORGOT PASSWORD DATABASE ERROR:",
            type(exc).__name__,
            str(exc),
        )

        raise HTTPException(
            status_code=500,
            detail="Unable to reset your password.",
        ) from exc

    except Exception as exc:
        print(
            "FORGOT PASSWORD RESET ERROR:",
            type(exc).__name__,
            str(exc),
        )

        raise HTTPException(
            status_code=500,
            detail="Unable to reset your password. Please try again.",
        )

    # Successful password reset
    if result_status == "success":

        notification_sent = False

        try:
            if recipient_email:
                send_password_change_email(recipient_email)
                notification_sent = True

        except Exception as exc:
            print(
                "FORGOT PASSWORD CONFIRMATION EMAIL ERROR:",
                type(exc).__name__,
                str(exc),
            )

        return {
            "success": True,
            "message": "Password reset successfully.",
            "notification_sent": notification_sent,
        }

    error_messages = {
        "reused_password": (
            "You cannot reuse any of your last 3 passwords. "
            "Please choose a new password."
        ),
        "weak_password": (
            "Password must contain 8-64 characters, "
            "including uppercase, lowercase, number, "
            "and special character."
        ),
        "invalid": "Invalid password recovery session.",
    }

    raise HTTPException(
        status_code=400,
        detail=error_messages[result_status],
    )

# =========================================================
# FORGOT PASSWORD - GENERATE CAPTCHA
# =========================================================

@app.post("/api/auth/forgot-password/captcha")
def generate_forgot_password_captcha(
    data: ForgotPasswordCaptchaRequest,
):
    try:
        # Generate a simple arithmetic CAPTCHA
        first_number = secrets.randbelow(9) + 1
        second_number = secrets.randbelow(9) + 1

        captcha_answer = str(first_number + second_number)
        challenge_token = secrets.token_urlsafe(32)

        challenge_token_hash = hashlib.sha256(
            challenge_token.encode("utf-8")
        ).hexdigest()

        captcha_answer_hash = password_hasher.hash(
            captcha_answer
        )

        expires_at = datetime.now(timezone.utc) + timedelta(
            minutes=5
        )

        with engine.begin() as connection:
            connection.execute(
                text("""
                    INSERT INTO password_reset_sessions (
                        challenge_token_hash,
                        captcha_answer_hash,
                        captcha_expires_at
                    )
                    VALUES (
                        :challenge_token_hash,
                        :captcha_answer_hash,
                        :expires_at
                    )
                """),
                {
                    "challenge_token_hash": challenge_token_hash,
                    "captcha_answer_hash": captcha_answer_hash,
                    "expires_at": expires_at,
                },
            )

        return {
            "message": "CAPTCHA challenge generated.",
            "challenge_token": challenge_token,
            "captcha_question": (
                f"What is {first_number} + {second_number}?"
            ),
            "expires_in_seconds": 300,
        }

    except Exception as exc:
        print(
            "Forgot password CAPTCHA error:",
            type(exc).__name__,
            str(exc),
        )

        raise HTTPException(
            status_code=500,
            detail="Unable to generate CAPTCHA. Please try again.",
        )




# =========================================================
# FORGOT PASSWORD - VERIFY CAPTCHA
# =========================================================


@app.post("/api/auth/forgot-password/verify-captcha")
def verify_forgot_password_captcha(
    data: ForgotPasswordCaptchaVerifyRequest,
):
    challenge_token_hash = hashlib.sha256(
        data.challenge_token.encode("utf-8")
    ).hexdigest()

    try:
        with engine.begin() as connection:

            # 1. Retrieve CAPTCHA recovery session
            session = connection.execute(
                text("""
                    SELECT
                        id,
                        captcha_answer_hash,
                        captcha_expires_at,
                        captcha_used_at
                    FROM public.password_reset_sessions
                    WHERE challenge_token_hash = :token_hash
                    FOR UPDATE
                """),
                {"token_hash": challenge_token_hash},
            ).mappings().first()

            if not session:
                raise HTTPException(
                    status_code=400,
                    detail="Invalid CAPTCHA session. Generate a new CAPTCHA.",
                )

            if session["captcha_used_at"] is not None:
                raise HTTPException(
                    status_code=400,
                    detail="CAPTCHA has already been used. Generate a new one.",
                )

            if (
                session["captcha_expires_at"] is None
                or session["captcha_expires_at"]
                <= datetime.now(timezone.utc)
            ):
                raise HTTPException(
                    status_code=400,
                    detail="CAPTCHA expired. Generate a new one.",
                )

            # 2. Verify CAPTCHA answer
            try:
                captcha_valid = password_hasher.verify(
                    data.captcha_answer.strip(),
                    session["captcha_answer_hash"],
                )
            except Exception:
                captcha_valid = False

            if not captcha_valid:
                raise HTTPException(
                    status_code=400,
                    detail="Incorrect CAPTCHA answer. Please try again.",
                )

            # 3. Find registered user
            user = connection.execute(
                text("""
                    SELECT id
                    FROM public.users
                    WHERE LOWER(username) = LOWER(:username)
                    LIMIT 1
                """),
                {"username": data.username.strip()},
            ).mappings().first()

            if not user:
                raise HTTPException(
                    status_code=400,
                    detail="Unable to verify account recovery details.",
                )

            # 4. Retrieve the user's registered security questions
            security_questions = connection.execute(
                text("""
                    SELECT
                        q.id AS question_id,
                        q.question_text
                    FROM public.user_security_answers usa
                    INNER JOIN public.security_questions q
                        ON q.id = usa.question_id
                    WHERE usa.user_id = :user_id
                      AND q.is_active = TRUE
                    ORDER BY q.id ASC
                """),
                {"user_id": user["id"]},
            ).mappings().all()

            if len(security_questions) != 3:
                raise HTTPException(
                    status_code=400,
                    detail="Security questions are not properly configured.",
                )

            # 5. Mark CAPTCHA as used and associate recovery session
            connection.execute(
                text("""
                    UPDATE public.password_reset_sessions
                    SET
                        user_id = :user_id,
                        captcha_used_at = CURRENT_TIMESTAMP
                    WHERE id = :session_id
                """),
                {
                    "user_id": user["id"],
                    "session_id": session["id"],
                },
            )

            # 6. Prepare security questions response
            questions_response = [
                {
                    "question_id": row["question_id"],
                    "question_text": row["question_text"],
                }
                for row in security_questions
            ]

        # 7. Return successful CAPTCHA verification
        return {
            "success": True,
            "message": "CAPTCHA verified successfully.",
            "challenge_token": data.challenge_token,
            "next_step": "security_questions",
            "security_questions": questions_response,
        }

    except HTTPException:
        raise

    except Exception as exc:
        print(
            "Forgot password CAPTCHA verification error:",
            type(exc).__name__,
            str(exc),
        )

        raise HTTPException(
            status_code=500,
            detail="Unable to verify CAPTCHA. Please try again.",
        )



# =========================================================
# REQUEST CHANGE PASSWORD OTP
# =========================================================

@app.post("/api/auth/change-password/request-otp")
def request_change_password_otp(
    current_user: dict = Depends(get_current_user),
):
    try:
        with engine.begin() as connection:
            otp = create_otp(
                connection,
                int(current_user["id"]),
                "password_reset",
            )

        send_otp_email(
            str(current_user["email"]),
            otp,
            purpose="password_reset",
        )

        return {
            "message": "Password verification code sent to your registered email."
        }

    except HTTPException:
        raise

    except Exception as exc:
        print(
            "Change password OTP email error:",
            type(exc).__name__,
        )

        raise HTTPException(
            status_code=503,
            detail="Unable to send verification code. Please try again.",
        )

# =========================================================
# CONFIRM CHANGE PASSWORD OTP
# =========================================================


@app.post("/api/auth/change-password/confirm")
def confirm_change_password(
    data: ChangePasswordRequest,
    current_user: dict = Depends(get_current_user),
):
    result_status = "invalid"
    recipient_email = None

    try:
        with engine.begin() as connection:

            user_id = int(current_user["id"])

            # Get the latest unused password reset OTP
            otp_row = connection.execute(
                text("""
                    SELECT
                        id,
                        otp_hash,
                        expires_at,
                        attempts,
                        max_attempts
                    FROM email_otps
                    WHERE user_id = :user_id
                      AND purpose = 'password_reset'
                      AND used_at IS NULL
                    ORDER BY created_at DESC
                    LIMIT 1
                    FOR UPDATE
                """),
                {"user_id": user_id},
            ).mappings().first()

            if otp_row is None:
                result_status = "missing"

            elif otp_row["attempts"] >= otp_row["max_attempts"]:
                result_status = "locked"

            elif otp_row["expires_at"] <= datetime.now(timezone.utc):
                connection.execute(
                    text("""
                        UPDATE email_otps
                        SET used_at = CURRENT_TIMESTAMP
                        WHERE id = :id
                    """),
                    {"id": otp_row["id"]},
                )
                result_status = "expired"

            else:
                # Verify OTP
                try:
                    valid_otp = password_hasher.verify(
                        otp_row["otp_hash"],
                        data.otp,
                    )
                except Exception:
                    valid_otp = False

                if not valid_otp:
                    connection.execute(
                        text("""
                            UPDATE email_otps
                            SET attempts = attempts + 1
                            WHERE id = :id
                        """),
                        {"id": otp_row["id"]},
                    )
                    result_status = "invalid"

                else:
                    new_password = data.new_password

                    # Validate password strength
                    if (
                        len(new_password) < 8
                        or len(new_password) > 64
                        or not re.search(r"[A-Z]", new_password)
                        or not re.search(r"[a-z]", new_password)
                        or not re.search(r"[0-9]", new_password)
                        or not re.search(r"[^A-Za-z0-9]", new_password)
                    ):
                        result_status = "weak_password"

                    else:
                        # Get current password hash and email
                        user_row = connection.execute(
                            text("""
                                SELECT
                                    password_hash,
                                    email
                                FROM public.users
                                WHERE id = :user_id
                                FOR UPDATE
                            """),
                            {"user_id": user_id},
                        ).mappings().first()

                        if user_row is None:
                            raise HTTPException(
                                status_code=404,
                                detail="Account not found.",
                            )

                        recipient_email = user_row["email"]

                        # Get latest password history
                        history_rows = connection.execute(
                            text("""
                                SELECT password_hash
                                FROM public.password_history
                                WHERE user_id = :user_id
                                ORDER BY created_at DESC, id DESC
                                LIMIT 3
                            """),
                            {"user_id": user_id},
                        ).mappings().all()

                        # Include current password
                        previous_hashes = [
                            user_row["password_hash"]
                        ]

                        previous_hashes.extend(
                            row["password_hash"]
                            for row in history_rows
                        )

                        # Prevent password reuse
                        password_reused = False

                        for old_hash in previous_hashes:
                            try:
                                if password_hasher.verify(
                                    old_hash,
                                    new_password,
                                ):
                                    password_reused = True
                                    break
                            except Exception:
                                continue

                        if password_reused:
                            result_status = "reused_password"

                        else:
                            # Hash new password
                            new_password_hash = password_hasher.hash(
                                new_password
                            )

                            # Update account password
                            connection.execute(
                                text("""
                                    UPDATE public.users
                                    SET password_hash = :password_hash
                                    WHERE id = :user_id
                                """),
                                {
                                    "password_hash": new_password_hash,
                                    "user_id": user_id,
                                },
                            )

                            # Save new password hash in history
                            connection.execute(
                                text("""
                                    INSERT INTO public.password_history (
                                        user_id,
                                        password_hash
                                    )
                                    VALUES (
                                        :user_id,
                                        :password_hash
                                    )
                                """),
                                {
                                    "user_id": user_id,
                                    "password_hash": new_password_hash,
                                },
                            )

                            # Keep only latest 3 history records
                            connection.execute(
                                text("""
                                    DELETE FROM public.password_history
                                    WHERE user_id = :user_id
                                      AND id NOT IN (
                                          SELECT id
                                          FROM public.password_history
                                          WHERE user_id = :user_id
                                          ORDER BY created_at DESC, id DESC
                                          LIMIT 3
                                      )
                                """),
                                {"user_id": user_id},
                            )

                            # Mark OTP as used
                            connection.execute(
                                text("""
                                    UPDATE email_otps
                                    SET used_at = CURRENT_TIMESTAMP
                                    WHERE id = :id
                                """),
                                {"id": otp_row["id"]},
                            )

                            result_status = "success"

    except HTTPException:
        raise

    except SQLAlchemyError as exc:
        print(
            "CHANGE PASSWORD DATABASE ERROR:",
            type(exc).__name__,
        )

        raise HTTPException(
            status_code=500,
            detail="Unable to update your password.",
        ) from exc

    # Successful password change
    if result_status == "success":

        # Record security activity
        log_activity(
            action="PASSWORD_CHANGED",
            description="User successfully changed their password.",
            user_id=int(current_user["id"]),
        )

        # Send password change confirmation email
        notification_sent = False

        try:
            if recipient_email:
                send_password_change_email(recipient_email)
                notification_sent = True

        except Exception as exc:
            print(
                "PASSWORD CHANGE EMAIL ERROR:",
                type(exc).__name__,
            )

        return {
            "success": True,
            "message": "Password changed successfully.",
            "notification_sent": notification_sent,
        }

    error_messages = {
        "missing": "No active password verification code found.",
        "locked": "Too many incorrect attempts. Please request a new code.",
        "expired": "Verification code expired. Please request a new code.",
        "invalid": "Incorrect verification code.",
        "reused_password": "You cannot reuse any of your last 3 passwords. Please choose a new password.",
        "weak_password": "Password must contain 8-64 characters, including uppercase, lowercase, number, and special character.",
    }

    raise HTTPException(
        status_code=400,
        detail=error_messages[result_status],
    )

# =========================================================
# VERIFY REGISTRATION EMAIL OTP
# =========================================================

@app.post("/api/auth/verify-email")
def verify_registration_email(data: VerifyEmailOTPRequest):

    email = str(data.email).strip().lower()
    result_status = "invalid"

    try:
        with engine.begin() as connection:

            user = connection.execute(
                text("""
                    SELECT id, email_verified
                    FROM users
                    WHERE email = :email
                    FOR UPDATE
                """),
                {"email": email},
            ).mappings().first()

            if user is None:
                result_status = "invalid"

            elif user["email_verified"]:
                result_status = "already_verified"

            else:
                otp_row = connection.execute(
                    text("""
                        SELECT
                            id,
                            otp_hash,
                            expires_at,
                            attempts,
                            max_attempts
                        FROM email_otps
                        WHERE user_id = :user_id
                          AND purpose = 'registration'
                          AND used_at IS NULL
                        ORDER BY created_at DESC
                        LIMIT 1
                        FOR UPDATE
                    """),
                    {"user_id": user["id"]},
                ).mappings().first()

                if otp_row is None:
                    result_status = "missing"

                elif otp_row["attempts"] >= otp_row["max_attempts"]:
                    result_status = "locked"

                elif otp_row["expires_at"] <= datetime.now(timezone.utc):
                    connection.execute(
                        text("""
                            UPDATE email_otps
                            SET used_at = CURRENT_TIMESTAMP
                            WHERE id = :id
                        """),
                        {"id": otp_row["id"]},
                    )
                    result_status = "expired"

                else:
                    valid = password_hasher.verify(
                        data.otp,
                        otp_row["otp_hash"],
                    )

                    if not valid:
                        connection.execute(
                            text("""
                                UPDATE email_otps
                                SET attempts = attempts + 1
                                WHERE id = :id
                            """),
                            {"id": otp_row["id"]},
                        )
                        result_status = "invalid"

                    else:
                        connection.execute(
                            text("""
                                UPDATE email_otps
                                SET used_at = CURRENT_TIMESTAMP
                                WHERE id = :id
                            """),
                            {"id": otp_row["id"]},
                        )

                        connection.execute(
                            text("""
                                UPDATE users
                                SET email_verified = TRUE
                                WHERE id = :user_id
                            """),
                            {"user_id": user["id"]},
                        )

                        result_status = "verified"

    except SQLAlchemyError as exc:
        raise HTTPException(
            status_code=500,
            detail="Could not verify the email because of a database error.",
        ) from exc

    if result_status == "verified":
        return {
            "message": "Email verified successfully. You can now log in."
        }

    if result_status == "already_verified":
        return {
            "message": "This email is already verified."
        }

    if result_status == "expired":
        raise HTTPException(
            status_code=400,
            detail="The OTP has expired. Please request a new code.",
        )

    if result_status == "locked":
        raise HTTPException(
            status_code=429,
            detail="Too many incorrect OTP attempts. Request a new code.",
        )

    if result_status == "missing":
        raise HTTPException(
            status_code=400,
            detail="No active registration OTP found. Please request a new code.",
        )

    raise HTTPException(
        status_code=400,
        detail="Invalid email or OTP.",
    )






@app.post("/api/auth/verify-login-otp")
def verify_login_otp(data: VerifyLoginOTPRequest):

    email = str(data.email).strip().lower()
    result_status = "invalid"
    user = None

    try:
        with engine.begin() as connection:

            user = connection.execute(
                text("""
                    SELECT
                        id,
                        full_name,
                        email,
                        phone_number,
                        role,
                        is_active,
                        email_verified
                    FROM public.users
                    WHERE email = :email
                    FOR UPDATE
                """),
                {"email": email},
            ).mappings().first()

            if user is None:
                result_status = "invalid"

            elif not user["is_active"] or not user["email_verified"]:
                result_status = "invalid"

            else:
                otp_row = connection.execute(
                    text("""
                        SELECT
                            id,
                            otp_hash,
                            expires_at,
                            attempts,
                            max_attempts
                        FROM public.email_otps
                        WHERE user_id = :user_id
                          AND purpose = 'login'
                          AND used_at IS NULL
                        ORDER BY created_at DESC
                        LIMIT 1
                        FOR UPDATE
                    """),
                    {"user_id": user["id"]},
                ).mappings().first()

                if otp_row is None:
                    result_status = "missing"

                elif otp_row["attempts"] >= otp_row["max_attempts"]:
                    result_status = "locked"

                elif otp_row["expires_at"] <= datetime.now(timezone.utc):
                    connection.execute(
                        text("""
                            UPDATE public.email_otps
                            SET used_at = CURRENT_TIMESTAMP
                            WHERE id = :id
                        """),
                        {"id": otp_row["id"]},
                    )
                    result_status = "expired"

                else:
                    valid = password_hasher.verify(
                        data.otp,
                        otp_row["otp_hash"],
                    )

                    if not valid:
                        connection.execute(
                            text("""
                                UPDATE public.email_otps
                                SET attempts = attempts + 1
                                WHERE id = :id
                            """),
                            {"id": otp_row["id"]},
                        )
                        result_status = "invalid"

                    else:
                        # Mark OTP as used
                        connection.execute(
                            text("""
                                UPDATE public.email_otps
                                SET used_at = CURRENT_TIMESTAMP
                                WHERE id = :id
                            """),
                            {"id": otp_row["id"]},
                        )

                        # Reset failed login attempts and account lockout
                        connection.execute(
                            text("""
                                UPDATE public.users
                                SET failed_login_attempts = 0,
                                    locked_until = NULL
                                WHERE id = :user_id
                            """),
                            {"user_id": user["id"]},
                        )

                        result_status = "verified"

    except SQLAlchemyError as exc:
        print("LOGIN OTP DATABASE ERROR:", type(exc).__name__)
        raise HTTPException(
            status_code=500,
            detail="Could not verify the login code.",
        ) from exc

    if result_status == "verified":

        access_token = create_access_token(
            user_id=user["id"],
            role=user["role"],
        )

        log_activity(
            action="USER_LOGIN",
            description=(
                f"{user['full_name']} successfully logged in "
                f"as {user['role']} after OTP verification."
            ),
            user_id=user["id"],
        )

        return {
            "message": "Login verified successfully.",
            "access_token": access_token,
            "token_type": "bearer",
            "expires_in": JWT_ACCESS_TOKEN_EXPIRE_MINUTES * 60,
            "user": {
                "id": user["id"],
                "full_name": user["full_name"],
                "email": user["email"],
                "phone_number": user["phone_number"],
                "role": user["role"],
            },
        }

    if result_status == "expired":
        raise HTTPException(
            status_code=400,
            detail="The login OTP has expired. Please log in again.",
        )

    if result_status == "locked":
        raise HTTPException(
            status_code=429,
            detail="Too many incorrect OTP attempts. Please log in again.",
        )

    if result_status == "missing":
        raise HTTPException(
            status_code=400,
            detail="No active login OTP found. Please log in again.",
        )

    raise HTTPException(
        status_code=400,
        detail="Invalid email or OTP.",
    )




# =========================================================
# RESEND REGISTRATION OTP
# =========================================================

@app.post("/api/auth/resend-registration-otp")
def resend_registration_otp(data: ResendEmailOTPRequest):

    email = str(data.email).strip().lower()

    try:
        with engine.begin() as connection:

            user = connection.execute(
                text("""
                    SELECT id, email_verified
                    FROM users
                    WHERE email = :email
                    FOR UPDATE
                """),
                {"email": email},
            ).mappings().first()

            if user is None:
                return {
                    "message": (
                        "If the account is pending verification, "
                        "a new code will be sent."
                    )
                }

            if user["email_verified"]:
                return {
                    "message": "This email is already verified."
                }

            otp = create_otp(
                connection,
                user["id"],
                "registration",
            )

        try:
            send_otp_email(email, otp, "registration")

        except (
            OSError,
            smtplib.SMTPException,
            RuntimeError,
            ValueError,
        ) as exc:
            print(f"SMTP ERROR TYPE: {type(exc).__name__}")
            print(f"SMTP ERROR DETAILS: {exc}")

            raise HTTPException(
                status_code=503,
                detail="Could not send the verification email. Check SMTP settings.",
            ) from exc

        return {
            "message": "A new verification code has been sent."
        }

    except HTTPException:
        raise

    except SQLAlchemyError as exc:
        print(f"DATABASE ERROR: {type(exc).__name__}: {exc}")

        raise HTTPException(
            status_code=500,
            detail="Could not create a new verification code.",
        ) from exc

# =========================================================
# LOGIN ACCOUNT LOCKOUT SETTINGS
# =========================================================

LOGIN_LOCKOUT_TIERS = {
    3: 15,   # 3 failed attempts = 15 seconds
    6: 30,   # 6 failed attempts = 30 seconds
    9: 60,   # 9 or more failed attempts = 60 seconds
}


# =========================================================
# LOGIN WITH JWT AUTHENTICATION AND TIERED ACCOUNT LOCKOUT
# =========================================================

@app.post("/api/auth/login")
def login_user(data: LoginRequest):

    email = str(data.email).strip().lower()
    now = datetime.now(timezone.utc)

    user = None
    login_error = None
    failed_attempts = 0
    locked_until = None
    password_is_valid = False
    otp = None

    try:
        with engine.begin() as connection:

            user = connection.execute(
                text("""
                    SELECT
                        id,
                        full_name,
                        email,
                        phone_number,
                        password_hash,
                        role,
                        is_active,
                        email_verified,
                        failed_login_attempts,
                        locked_until
                    FROM public.users
                    WHERE email = :email
                    FOR UPDATE
                """),
                {"email": email},
            ).mappings().first()

            if user is None:
                login_error = "Invalid email or password."

            else:
                failed_attempts = int(
                    user["failed_login_attempts"] or 0
                )
                locked_until = user["locked_until"]

                if locked_until is not None:

                    if locked_until.tzinfo is None:
                        locked_until = locked_until.replace(
                            tzinfo=timezone.utc
                        )

                    if locked_until > now:
                        remaining_seconds = max(
                            1,
                            int((locked_until - now).total_seconds()),
                        )

                        login_error = (
                            "Account locked. Please try again in "
                            f"{remaining_seconds} seconds."
                        )

                    else:
                        # Lockout expired.
                        # IMPORTANT: Keep the cumulative failed attempts.
                        connection.execute(
                            text("""
                                UPDATE public.users
                                SET locked_until = NULL
                                WHERE id = :user_id
                            """),
                            {"user_id": user["id"]},
                        )

                        locked_until = None

                if login_error is None:

                    password_is_valid = password_hasher.verify(
                        data.password,
                        user["password_hash"],
                    )

                    if not password_is_valid:

                        failed_attempts += 1

                        # Find the applicable lockout tier.
                        applicable_tier = max(
                            (
                                threshold
                                for threshold in LOGIN_LOCKOUT_TIERS
                                if failed_attempts >= threshold
                            ),
                            default=None,
                        )

                        if applicable_tier is not None:

                            lockout_seconds = LOGIN_LOCKOUT_TIERS[
                                applicable_tier
                            ]

                            locked_until = now + timedelta(
                                seconds=lockout_seconds
                            )

                            connection.execute(
                                text("""
                                    UPDATE public.users
                                    SET failed_login_attempts = :attempts,
                                        locked_until = :locked_until
                                    WHERE id = :user_id
                                """),
                                {
                                    "attempts": failed_attempts,
                                    "locked_until": locked_until,
                                    "user_id": user["id"],
                                },
                            )

                            login_error = (
                                f"Account locked after {failed_attempts} "
                                f"failed login attempts. Please try again "
                                f"after {lockout_seconds} seconds."
                            )

                        else:

                            connection.execute(
                                text("""
                                    UPDATE public.users
                                    SET failed_login_attempts = :attempts
                                    WHERE id = :user_id
                                """),
                                {
                                    "attempts": failed_attempts,
                                    "user_id": user["id"],
                                },
                            )

                            next_threshold = min(
                                threshold
                                for threshold in LOGIN_LOCKOUT_TIERS
                                if threshold > failed_attempts
                            )

                            remaining_attempts = (
                                next_threshold - failed_attempts
                            )

                            login_error = (
                                "Invalid email or password. "
                                f"{remaining_attempts} attempt(s) "
                                "remaining before the next lockout."
                            )

                    elif not user["is_active"]:

                        login_error = (
                            "This account is inactive. "
                            "Contact the administrator."
                        )

                    elif not user["email_verified"]:

                        login_error = (
                            "Please verify your email before logging in."
                        )

                    else:
                        # Correct password: create login OTP.
                        # Failed attempts are reset only after OTP succeeds.
                        otp = create_otp(
                            connection,
                            int(user["id"]),
                            "login",
                        )

        if login_error is not None:

            log_activity(
                action="LOGIN_FAILED",
                description=f"Failed login attempt for {email}.",
                user_id=user["id"] if user else None,
            )

            if locked_until is not None and locked_until > now:

                remaining_seconds = max(
                    1,
                    int((locked_until - now).total_seconds()),
                )

                raise HTTPException(
                    status_code=429,
                    detail=login_error,
                    headers={
                        "Retry-After": str(remaining_seconds)
                    },
                )

            if (
                user is not None
                and password_is_valid
                and (
                    not user["is_active"]
                    or not user["email_verified"]
                )
            ):
                raise HTTPException(
                    status_code=403,
                    detail=login_error,
                )

            raise HTTPException(
                status_code=401,
                detail=login_error,
            )

        # Send OTP after database transaction commits.
        try:
            send_otp_email(
                str(user["email"]),
                otp,
                purpose="login",
            )

        except (
            OSError,
            smtplib.SMTPException,
            RuntimeError,
            ValueError,
        ) as exc:

            print(
                "LOGIN OTP EMAIL ERROR:",
                type(exc).__name__,
            )

            raise HTTPException(
                status_code=503,
                detail=(
                    "Your password is correct, but the login "
                    "verification email could not be sent. "
                    "Please try again."
                ),
            ) from exc

        log_activity(
            action="LOGIN_OTP_SENT",
            description=(
                f"Login verification code sent to {email}."
            ),
            user_id=user["id"],
        )

        return {
            "message": "Login verification code sent to your email.",
            "email": user["email"],
            "verification_required": True,
        }

    except HTTPException:
        raise

    except SQLAlchemyError as exc:

        print(
            f"LOGIN DATABASE ERROR: "
            f"{type(exc).__name__}: {exc}"
        )

        raise HTTPException(
            status_code=500,
            detail="Login failed because of a database error.",
        ) from exc



# =========================================================
# MILKFISH FRY IDENTIFICATION - YOLO11n
# =========================================================




@app.post("/api/identify/predict")
async def predict_milkfish(
    file: UploadFile = File(...),
    density_method: str | None = Form(default=None),
    measurement_value: float | None = Form(default=None),
    current_user: dict = Depends(get_current_user),
):
    density_method = (
        density_method.strip().lower()
        if density_method else None
    )

    estimated_density = None

    # Validate density inputs
    if density_method is not None or measurement_value is not None:
        if density_method not in ("volume", "area"):
            raise HTTPException(
                status_code=400,
                detail="Density method must be volume or area.",
            )

        if measurement_value is None or measurement_value <= 0:
            raise HTTPException(
                status_code=400,
                detail="Measurement value must be greater than zero.",
            )

    allowed_types = {
        "image/jpeg",
        "image/png",
        "image/webp",
    }

    if file.content_type not in allowed_types:
        raise HTTPException(
            status_code=400,
            detail="Only JPG, PNG, and WEBP images are allowed.",
        )

    contents = await file.read()

    if not contents:
        raise HTTPException(
            status_code=400,
            detail="Uploaded image is empty.",
        )

    if len(contents) > MAX_IMAGE_SIZE:
        raise HTTPException(
            status_code=413,
            detail="Image size must not exceed 10 MB.",
        )

    try:
        image = Image.open(
            io.BytesIO(contents)
        ).convert("RGB")

    except (UnidentifiedImageError, OSError) as exc:
        raise HTTPException(
            status_code=400,
            detail="The uploaded file is not a valid image.",
        ) from exc

  
    try:
        # Get the latest Admin-configured confidence threshold
        with engine.connect() as connection:
            settings = connection.execute(
                text("""
                    SELECT confidence_threshold
                    FROM public.frycount_system_settings
                    WHERE id = 1
                """)
            ).mappings().first()

        if settings is None:
            raise HTTPException(
                status_code=503,
                detail="System confidence settings are unavailable.",
            )

        active_confidence_threshold = float(
            settings["confidence_threshold"]
        )

        if not 0.001 <= active_confidence_threshold <= 1.0:
            raise HTTPException(
                status_code=503,
                detail="System confidence threshold is invalid.",
            )

        # Load YOLO11n model
        model = get_yolo_model()


        with model_lock:
            results = model.predict(
                source=image,
                conf=active_confidence_threshold,
                imgsz=IMAGE_SIZE,
                device="cpu",
                verbose=False,
            )

        if not results:
            raise RuntimeError("YOLO returned no prediction results.")

        result = results[0]

        # IMPORTANT: Initialize count before detection loop.
        detections = []
        milkfish_count = 0

        # Collect detected milkfish
        if result.boxes is not None:
            for box in result.boxes:
                confidence = float(box.conf[0].item())

                detections.append({
                    "class_name": "Milkfish",
                    "confidence": round(confidence, 4),
                    "confidence_percent": round(
                        confidence * 100, 2
                    ),
                    "bounding_box": [
                        round(float(value), 2)
                        for value in box.xyxy[0].tolist()
                    ],
                })

        # Count after processing all detections.
        milkfish_count = len(detections)

        # Calculate density
        if density_method is not None and measurement_value is not None:
            estimated_density = round(
                milkfish_count / measurement_value,
                3
            )

        # Generate annotated image
        annotated_image = result.plot()

        annotated_pil = Image.fromarray(
            annotated_image[:, :, ::-1]
        )

        image_buffer = io.BytesIO()

        annotated_pil.save(
            image_buffer,
            format="JPEG",
            quality=85,
        )

        encoded_image = base64.b64encode(
            image_buffer.getvalue()
        ).decode("utf-8")

        # Prepare history information
        original_filename = os.path.basename(
            file.filename or "uploaded_image"
        )[:255]

        # Save successful analysis to PostgreSQL
        with engine.begin() as connection:
            history_result = connection.execute(
                text("""
                    INSERT INTO analysis_history (
                        user_id,
                        original_filename,
                        milkfish_count,
                        image_width,
                        image_height,
                        model_name,
                        confidence_threshold,
                        density_method,
                        measurement_value,
                        estimated_density
                    )
                    VALUES (
                        :user_id,
                        :original_filename,
                        :milkfish_count,
                        :image_width,
                        :image_height,
                        :model_name,
                        :confidence_threshold,
                        :density_method,
                        :measurement_value,
                        :estimated_density
                    )
                    RETURNING id, created_at
                """),
                {
                    "user_id": current_user["id"],
                    "original_filename": original_filename,
                    "milkfish_count": milkfish_count,
                    "image_width": image.width,
                    "image_height": image.height,
                    "model_name": "YOLO11n",
                    "confidence_threshold": active_confidence_threshold,
                    "density_method": density_method,
                    "measurement_value": measurement_value,
                    "estimated_density": estimated_density,
                },
            ).mappings().one()

        # Record activity
        log_activity(
            action="MILKFISH_ANALYSIS",
            description=(
                f"Analyzed image '{original_filename}'. "
                f"Detected {milkfish_count} milkfish. "
                f"Analysis ID: {history_result['id']}."
            ),
            user_id=current_user["id"],
        )

        # Return prediction result
        return {
            "success": True,
            "message": "Milkfish identification completed and saved.",
            "history_id": history_result["id"],
            "created_at": history_result["created_at"].isoformat(),
            "model": "YOLO11n",
            "confidence_threshold": CONFIDENCE_THRESHOLD,
            "milkfish_count": milkfish_count,
            "total_detections": milkfish_count,
            "detections": detections,
            "image_width": image.width,
            "image_height": image.height,
            "density": {
                "method": density_method,
                "measurement_value": measurement_value,
                "estimated_density": estimated_density,
                "unit": (
                    "fry/L" if density_method == "volume"
                    else "fry/m²" if density_method == "area"
                    else None
                ),
            },
            "annotated_image": encoded_image,
        }

    except HTTPException:
        raise

    except SQLAlchemyError as exc:
        print(
            f"ANALYSIS DATABASE ERROR: "
            f"{type(exc).__name__}: {exc}"
        )

        raise HTTPException(
            status_code=500,
            detail="Prediction completed, but the analysis record could not be saved.",
        ) from exc

    except Exception as exc:
        print(
            f"MILKFISH PREDICTION ERROR: "
            f"{type(exc).__name__}: {exc}"
        )

        raise HTTPException(
            status_code=500,
            detail="Milkfish prediction failed. Check backend logs.",
        ) from exc



@app.get("/api/admin/analyses")
def get_admin_analyses(
    limit: int = 100,
    offset: int = 0,
    admin: dict = Depends(require_admin),
):
    try:
        limit = max(1, min(limit, 100))
        offset = max(0, offset)

        with engine.connect() as connection:
            total = connection.execute(
                text("""
                    SELECT COUNT(*)
                    FROM analysis_history
                """)
            ).scalar_one()

            records = connection.execute(
                text("""
                    SELECT
                        ah.id,
                        ah.user_id,
                        u.full_name AS user_name,
                        u.email AS user_email,
                        ah.original_filename,
                        ah.milkfish_count,
                        ah.image_width,
                        ah.image_height,
                        ah.model_name,
                        ah.confidence_threshold,
                        ah.density_method,
                        ah.measurement_value,
                        ah.estimated_density,
                        ah.created_at
                    FROM analysis_history AS ah
                    LEFT JOIN users AS u
                        ON u.id = ah.user_id
                    ORDER BY ah.created_at DESC
                    LIMIT :limit
                    OFFSET :offset
                """),
                {
                    "limit": limit,
                    "offset": offset,
                },
            ).mappings().all()

        analyses = [
            {
                "id": row["id"],
                "user_id": row["user_id"],
                "user_name": row["user_name"],
                "user_email": row["user_email"],
                "original_filename": row["original_filename"],
                "milkfish_count": row["milkfish_count"],
                "image_width": row["image_width"],
                "image_height": row["image_height"],
                "model_name": row["model_name"],
                "confidence_threshold": float(
                    row["confidence_threshold"]
                ) if row["confidence_threshold"] is not None else None,

                "density_method": row["density_method"],

"measurement_value": (
    float(row["measurement_value"])
    if row["measurement_value"] is not None
    else None
),

"estimated_density": (
    float(row["estimated_density"])
    if row["estimated_density"] is not None
    else None
),
                "created_at": (
                    row["created_at"].isoformat()
                    if row["created_at"] else None
                ),
            }
            for row in records
        ]

        return {
            "success": True,
            "total": total,
            "limit": limit,
            "offset": offset,
            "analyses": analyses,
        }

    except SQLAlchemyError as exc:
        print(f"ADMIN ANALYSIS ERROR: {exc}")

        raise HTTPException(
            status_code=500,
            detail="Unable to retrieve analysis records.",
        ) from exc
