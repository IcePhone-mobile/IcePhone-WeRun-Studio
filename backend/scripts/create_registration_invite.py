"""Generate a private registration code and a hash-only SQL statement for an operator."""

import argparse
import hashlib
import secrets
import sys
import time


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("grant", choices=("DEPARTMENT_LEAD", "TEACHER"))
    parser.add_argument("--department", choices=("IcePhone", "WeRun"))
    parser.add_argument("--hours", type=int, default=24, help="Validity in hours (1–168)")
    args = parser.parse_args()
    if (args.grant == "DEPARTMENT_LEAD") != (args.department is not None):
        parser.error("--department is required for DEPARTMENT_LEAD and not allowed for TEACHER")
    if not 1 <= args.hours <= 168:
        parser.error("--hours must be between 1 and 168")

    code = secrets.token_urlsafe(32)
    digest = hashlib.sha256(code.encode("ascii")).hexdigest()
    expires_at = time.time_ns() // 1_000_000 + args.hours * 3_600_000
    department = f"'{args.department}'" if args.department else "NULL"
    # The SQL is safe to capture separately; the code is a bearer credential.
    print("INSERT INTO registration_invite (token_hash, grant_type, organization, expires_at)")
    print(f"VALUES ('{digest}', '{args.grant}', {department}, {expires_at});")
    print(f"Private invite code (share only with the invitee): {code}", file=sys.stderr)


if __name__ == "__main__":
    main()
