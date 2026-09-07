"""
Run from ~/otuuse/otuuse_backend:
    python3 patch_payment_ui_backend.py
"""

# ── 1. ride-status endpoint: also return driver details for COMPLETED rides ───
with open('app/api/routes/routes.py') as f:
    routes = f.read()

old_status_check = """    if ride.status in [
        RideStatus.ACCEPTED,
        RideStatus.DRIVER_ARRIVING,
        RideStatus.IN_PROGRESS,
    ] and ride.driver_id:"""

new_status_check = """    if ride.status in [
        RideStatus.ACCEPTED,
        RideStatus.DRIVER_ARRIVING,
        RideStatus.IN_PROGRESS,
        RideStatus.COMPLETED,   # return driver phone so passenger can pay MoMo
    ] and ride.driver_id:"""

if old_status_check in routes:
    routes = routes.replace(old_status_check, new_status_check, 1)
    with open('app/api/routes/routes.py', 'w') as f:
        f.write(routes)
    print("OK  routes.py: ride-status returns driver details for COMPLETED")
else:
    print("SKP routes.py: already updated or anchor not found")

# ── 2. Add driver wallet endpoints ────────────────────────────────────────────
with open('app/api/routes/routes.py') as f:
    routes = f.read()

DRIVER_WALLET_ENDPOINTS = '''

@driver_router.post("/wallet/topup")
async def driver_initiate_topup(
    body: "TopupBody",
    current_user: Annotated[User, Depends(get_current_driver)],
    db: AsyncSession = Depends(get_db),
):
    """Driver initiates wallet top-up via PesaPal."""
    from app.services.payment import payment_service
    result = await payment_service.initiate_wallet_topup(
        user=current_user,
        amount_ugx=body.amount_ugx,
        db=db,
    )
    return result


@driver_router.post("/wallet/withdraw")
async def driver_withdraw(
    body: "DriverWithdrawBody",
    current_user: Annotated[User, Depends(get_current_driver)],
    db: AsyncSession = Depends(get_db),
):
    """Driver withdraws earnings to their mobile money number."""
    from app.services.payment import payment_service
    phone = body.phone_number or current_user.phone_number
    result = await payment_service.initiate_driver_withdrawal(
        driver=current_user,
        amount_ugx=body.amount_ugx,
        phone_number=phone,
        db=db,
    )
    return result

'''

# Add DriverWithdrawBody model if not present
if 'DriverWithdrawBody' not in routes:
    routes = routes.replace(
        'class ConfirmPaymentBody(BaseModel):',
        '''class DriverWithdrawBody(BaseModel):
    amount_ugx: int
    phone_number: str | None = None   # defaults to driver\'s registered number

class ConfirmPaymentBody(BaseModel):'''
    )

# Add endpoints before earnings endpoint
anchor = '@driver_router.get("/earnings")'
if anchor in routes and 'driver_withdraw' not in routes:
    routes = routes.replace(anchor, DRIVER_WALLET_ENDPOINTS + anchor, 1)
    with open('app/api/routes/routes.py', 'w') as f:
        f.write(routes)
    print("OK  routes.py: driver wallet top-up + withdraw endpoints added")
else:
    print("SKP routes.py: driver wallet endpoints already present")

print("\nBackend payment UI patches done.")
