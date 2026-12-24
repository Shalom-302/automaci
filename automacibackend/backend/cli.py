"""Project management commands that run *inside* the api container.

The host ``shaapi`` wrapper invokes these over ``docker compose exec``. For
example ``shaapi auth init`` runs, inside the container::

    python -m backend.cli create-admin --email you@example.com --password ...

Kept on argparse + asyncio (stdlib only) so it has no extra dependency beyond
the backend itself.
"""
from __future__ import annotations

import argparse
import asyncio


async def create_admin(email: str, password: str) -> int:
    """Create an admin user (idempotent) so you can log into Swagger."""
    from backend.app.admin.schema.user import UserRegister
    from backend.common.enums import Role as RoleEnum
    from backend.crud.crud_role import role_dao
    from backend.crud.crud_user import user_dao
    from backend.database.db_postgres import async_db_session
    from backend.models import Role

    async with async_db_session() as db:
        if await user_dao.get_by_email(db, email) is not None:
            print(f"[skip] A user with email {email} already exists.")
            return 0

        # user_dao.add() attaches the admin role *by name*, so make sure it
        # exists first. The Role model has no data_scope column, so we build it
        # directly rather than through CreateRoleParam.
        if await role_dao.get_by_name(db, RoleEnum.ADMIN.value) is None:
            db.add(Role(name=RoleEnum.ADMIN.value))
            await db.flush()

        await user_dao.add(db, UserRegister(email=email, password=password), role_name=RoleEnum.ADMIN.value)
        await db.commit()

    print(f"[ok] Admin user created: {email}")
    print("     Log in at /admin/api/v1/docs with this email and password.")
    return 0


async def promote_admin(phone: str) -> int:
    """Grant the admin role to a WhatsApp customer (they must have logged in once)."""
    from backend.common.enums import Role as RoleEnum
    from backend.core.conf import settings
    from backend.crud.crud_role import role_dao
    from backend.crud.crud_user import user_dao
    from backend.database.db_postgres import async_db_session
    from backend.database.db_redis import redis_client
    from backend.models import Role
    from backend.utils.phone import normalize_phone

    phone = normalize_phone(phone)
    async with async_db_session() as db:
        user = await user_dao.get_by_phone(db, phone)
        if user is None:
            print(f"[error] No account for {phone}: log in once in the app with WhatsApp first.")
            return 1
        role = await role_dao.get_by_name(db, RoleEnum.ADMIN.value)
        if role is None:
            role = Role(name=RoleEnum.ADMIN.value)
            db.add(role)
            await db.flush()
        if any(r.name == RoleEnum.ADMIN.value for r in user.roles):
            print(f"[skip] {phone} is already an admin.")
            return 0
        user.roles.append(role)
        x_id = user.x_id
        await db.commit()

    # The JWT middleware caches the user (and its roles) in Redis.
    await redis_client.delete(f"{settings.JWT_USER_REDIS_PREFIX}:{x_id}")
    print(f"[ok] {phone} is now an admin.")
    return 0


async def seed_demo(if_empty: bool = False) -> int:
    """Comptes et données de démonstration (développement uniquement, idempotent)."""
    from backend.core.conf import settings
    from backend.seed import seed_demo as run_seed

    if settings.ENVIRONMENT != "dev":
        print("[skip] Demo data is only seeded in dev.")
        return 0
    return await run_seed(if_empty=if_empty)


async def showcase() -> int:
    """Vitrine : catalogue fictif complet, chargeable en production (présentation, démonstration)."""
    from backend.seed import seed_demo as run_seed

    return await run_seed(if_empty=False, showcase=True)


def storage_init() -> int:
    """Ensure the configured object-storage bucket exists."""
    # Importing the singleton constructs the client, which creates the bucket
    # if it is missing (see MinioStorage.__init__).
    from backend.common.cloud_storage import mstorage
    from backend.core.conf import settings

    bucket = settings.MINIO_BUCKET_NAME
    if not mstorage.client.bucket_exists(bucket):
        mstorage.create_bucket()
        print(f"[ok] Created bucket: {bucket}")
    else:
        print(f"[skip] Bucket already exists: {bucket}")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(
        prog="backend.cli", description="automaci project management commands"
    )
    sub = parser.add_subparsers(dest="command", required=True)

    ca = sub.add_parser("create-admin", help="Create an admin user")
    ca.add_argument("--email", required=True, help="Admin email (login).")
    ca.add_argument("--password", required=True, help="Admin password.")

    sub.add_parser("storage-init", help="Ensure the object-storage bucket exists")

    pa = sub.add_parser("promote-admin", help="Grant the admin role to a WhatsApp customer")
    pa.add_argument("--phone", required=True, help="WhatsApp number, e.g. 0788016204 or +2250788016204.")

    sub.add_parser("vitrine", help="Load the demo catalogue, production included (idempotent)")
    sc = sub.add_parser("seed-demo", help="Create demo accounts and data (dev only)")
    sc.add_argument("--if-empty", action="store_true", help="Do nothing if demo data already exists.")

    args = parser.parse_args()
    if args.command == "create-admin":
        return asyncio.run(create_admin(args.email, args.password))
    if args.command == "storage-init":
        return storage_init()
    if args.command == "promote-admin":
        return asyncio.run(promote_admin(args.phone))
    if args.command == "vitrine":
        return asyncio.run(showcase())
    if args.command == "seed-demo":
        return asyncio.run(seed_demo(if_empty=args.if_empty))
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
