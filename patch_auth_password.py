"""
Run all backend patches for password-based auth:
    cd ~/otuuse/otuuse_backend
    python3 patch_auth_password.py
"""
import os

BASE = os.path.dirname(os.path.abspath(__file__))

def patch(path, old, new, label):
    with open(path) as f:
        content = f.read()
    if old in content:
        content = content.replace(old, new, 1)
        with open(path, 'w') as f:
            f.write(content)
        print(f"OK  {label}")
    elif new in content:
        print(f"SKP {label} (already applied)")
    else:
        print(f"ERR {label} - anchor not found")

# ── 1. security.py: add hash_password / verify_password ─────────────────────
patch(
    'app/core/security.py',
    'def hash_pin(pin: str) -> str:',
    '''def hash_password(password: str) -> str:
    """Hash a user password using bcrypt."""
    return pwd_context.hash(password)


def verify_password(plain: str, hashed: str) -> bool:
    """Verify a plain password against its bcrypt hash."""
    return pwd_context.verify(plain, hashed)


def hash_pin(pin: str) -> str:''',
    'security.py: hash_password + verify_password'
)

# ── 2. models.py: add password_hash + must_change_password to User ───────────
patch(
    'app/models/models.py',
    '    pin_hash = Column(String(200), nullable=True)  # admin-only 2nd factor; null until first admin login sets it',
    '    pin_hash = Column(String(200), nullable=True)  # admin-only 2nd factor; null until first admin login sets it\n'
    '    password_hash = Column(String(200), nullable=True)\n'
    '    must_change_password = Column(Boolean, default=False, nullable=False)',
    'models.py: password_hash + must_change_password on User'
)

# ── 3. TokenResponse: add must_change_password ───────────────────────────────
patch(
    'app/api/routes/auth.py',
    '''class TokenResponse(BaseModel):
    access_token: str
    refresh_token: str
    role: str
    user_id: str
    name: str = ""   # passenger/driver name for personalised UI''',
    '''class TokenResponse(BaseModel):
    access_token: str
    refresh_token: str
    role: str
    user_id: str
    name: str = ""
    must_change_password: bool = False   # driver first-login flag''',
    'auth.py: TokenResponse.must_change_password'
)

# ── 4. crud.py: update create_user to accept password ────────────────────────
patch(
    'app/services/crud.py',
    '''async def create_user(
    phone_number: str,
    name: str,
    role: str,
    db: AsyncSession,
) -> User:
    user = User(
        id=uuid.uuid4(),
        phone_number=phone_number,
        name=name,
        role=role,
        is_active=True,
        is_verified=False,
        wallet_balance_ugx=0,
    )''',
    '''async def create_user(
    phone_number: str,
    name: str,
    role: str,
    db: AsyncSession,
    password_hash: str = None,
    must_change_password: bool = False,
) -> User:
    user = User(
        id=uuid.uuid4(),
        phone_number=phone_number,
        name=name,
        role=role,
        is_active=True,
        is_verified=True,
        wallet_balance_ugx=0,
        password_hash=password_hash,
        must_change_password=must_change_password,
    )''',
    'crud.py: create_user accepts password_hash'
)

# ── 5. auth.py: add register + login + change-password endpoints ─────────────
with open('app/api/routes/auth.py') as f:
    auth = f.read()

NEW_ENDPOINTS = '''

# ════════════════════════════════════════════════════════════════════════════════
# Password-based authentication (replaces OTP for passengers and drivers)
# ════════════════════════════════════════════════════════════════════════════════

class RegisterBody(BaseModel):
    phone_number: str
    name: str
    password: str = Field(..., min_length=6, description="At least 6 characters")


class LoginBody(BaseModel):
    phone_number: str
    password: str


class ChangePasswordBody(BaseModel):
    old_password: str
    new_password: str = Field(..., min_length=6)


async def _build_token_response(user, db: AsyncSession) -> TokenResponse:
    """Create JWT pair, persist refresh token, return TokenResponse."""
    from datetime import datetime, timezone
    from app.core.security import hash_otp as _hash_token
    from app.models.models import RefreshToken
    from jose import jwt as _jwt
    from app.core.config import settings as _s

    now = datetime.now(timezone.utc)
    user.is_verified = True
    user.last_seen_at = now

    access_token = create_access_token(subject=str(user.id), role=user.role.value)
    refresh_token = create_refresh_token(subject=str(user.id), role=user.role.value)

    payload = _jwt.decode(refresh_token, _s.APP_SECRET_KEY, algorithms=[_s.JWT_ALGORITHM])
    db.add(RefreshToken(
        user_id=user.id,
        token_hash=_hash_token(refresh_token),
        jti=payload["jti"],
        expires_at=datetime.fromtimestamp(payload["exp"], tz=timezone.utc),
    ))
    await db.commit()

    return TokenResponse(
        access_token=access_token,
        refresh_token=refresh_token,
        role=user.role.value,
        user_id=str(user.id),
        name=user.name,
        must_change_password=bool(getattr(user, "must_change_password", False)),
    )


@router.post("/register", response_model=TokenResponse)
async def register(body: RegisterBody, db: AsyncSession = Depends(get_db)):
    """Passenger self-registration with phone + name + password."""
    from app.core.security import hash_password as _hp
    try:
        parsed = phonenumbers.parse(body.phone_number, "UG")
        normalized = phonenumbers.format_number(parsed, phonenumbers.PhoneNumberFormat.E164)
    except Exception:
        raise HTTPException(status_code=400, detail="Invalid phone number")

    existing = await get_user_by_phone(phone_number=normalized, db=db)
    if existing:
        raise HTTPException(status_code=409, detail="An account with this number already exists. Please log in.")

    user = await crud.create_user(
        phone_number=normalized,
        name=body.name.strip(),
        role="passenger",
        db=db,
        password_hash=_hp(body.password),
    )
    return await _build_token_response(user, db)


@router.post("/login", response_model=TokenResponse)
async def login(body: LoginBody, db: AsyncSession = Depends(get_db)):
    """Universal login for passengers, drivers, and admins."""
    from app.core.security import verify_password as _vp
    try:
        parsed = phonenumbers.parse(body.phone_number, "UG")
        normalized = phonenumbers.format_number(parsed, phonenumbers.PhoneNumberFormat.E164)
    except Exception:
        raise HTTPException(status_code=400, detail="Invalid phone number")

    user = await get_user_by_phone(phone_number=normalized, db=db)
    if not user:
        raise HTTPException(status_code=401, detail="No account found with this number")

    if not user.password_hash:
        raise HTTPException(
            status_code=401,
            detail="This account was set up before the password system. "
                   "Please contact the administrator to reset your access.",
        )

    if not _vp(body.password, user.password_hash):
        raise HTTPException(status_code=401, detail="Incorrect password")

    if not user.is_active:
        raise HTTPException(status_code=403, detail="Your account has been suspended. Contact the administrator.")

    return await _build_token_response(user, db)


@router.post("/change-password")
async def change_password(
    body: ChangePasswordBody,
    current_user: Annotated[User, Depends(get_current_user)],
    db: AsyncSession = Depends(get_db),
):
    """Change password. Required for drivers on first login."""
    from app.core.security import verify_password as _vp, hash_password as _hp
    from sqlalchemy import update as _update

    if not current_user.password_hash or not _vp(body.old_password, current_user.password_hash):
        raise HTTPException(status_code=401, detail="Current password is incorrect")

    await db.execute(
        _update(User).where(User.id == current_user.id).values(
            password_hash=_hp(body.new_password),
            must_change_password=False,
        )
    )
    await db.commit()
    return {"message": "Password updated successfully"}

'''

# Append before the Token Refresh section
anchor = '# ── Token Refresh ──'
if anchor in auth and '/register' not in auth:
    auth = auth.replace(anchor, NEW_ENDPOINTS + anchor, 1)
    with open('app/api/routes/auth.py', 'w') as f:
        f.write(auth)
    print("OK  auth.py: register + login + change-password added")
else:
    print("SKP auth.py: endpoints already present or anchor not found")

# ── 6. admin.py: onboard driver sets user.password_hash ─────────────────────
patch(
    'app/api/routes/admin.py',
    "from app.core.security import hash_pin, verify_pin",
    "from app.core.security import hash_pin, verify_pin, hash_password as _hash_pw",
    'admin.py: import hash_password'
)

patch(
    'app/api/routes/admin.py',
    '        pin_hash=hash_pin(body.initial_pin),\n        invite_code=invite_code,',
    '        pin_hash=hash_pin(body.initial_pin),\n        invite_code=invite_code,\n        plate_number=body.plate_number,',
    'admin.py: plate_number in driver profile (skip if already there)'
)

# Set password_hash on the User during onboarding
patch(
    'app/api/routes/admin.py',
    '    user.is_verified = True\n    db.add(driver_profile)',
    '    user.is_verified = True\n'
    '    user.password_hash = _hash_pw(body.initial_pin)  # driver logs in with initial PIN\n'
    '    user.must_change_password = True                  # forced to change on first login\n'
    '    db.add(driver_profile)',
    'admin.py: onboard sets user.password_hash + must_change_password'
)

print("\nAll patches done. Run: alembic upgrade head")
