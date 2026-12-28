"""Password hashing with Argon2id.

The settings follow the OWASP minimum (19 MiB, 2 passes, 1 lane). The library's defaults use
more memory, which could exhaust a small container when several people log in at once.
"""

from argon2 import PasswordHasher
from argon2.exceptions import InvalidHashError, VerificationError

_hasher = PasswordHasher(time_cost=2, memory_cost=19 * 1024, parallelism=1)

# Checked when an account does not exist, so both cases take a similar time.
_UNKNOWN_ACCOUNT_HASH = _hasher.hash("no account uses this value")


def hash_password(password: str) -> str:
    return _hasher.hash(password)


def verify_password(password_hash: str | None, password: str) -> bool:
    try:
        matches = _hasher.verify(password_hash or _UNKNOWN_ACCOUNT_HASH, password)
    except VerificationError, InvalidHashError:
        return False
    return matches and password_hash is not None


def needs_rehash(password_hash: str) -> bool:
    return _hasher.check_needs_rehash(password_hash)
