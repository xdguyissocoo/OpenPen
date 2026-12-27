#!/bin/sh
''':'
exec python3 "$0" "$@"
'''
"""OpenPen :: bounded credential audit for authorized HTTP Basic / FTP lab services."""
import argparse
import base64
import ftplib
import http.client
import ssl
import sys
import time

MAX_ATTEMPTS = 500


def read_lines(path):
    with open(path, "r", encoding="utf-8", errors="replace") as fh:
        return [l.strip() for l in fh if l.strip() and not l.startswith("#")]


def check_http(host, port, use_ssl, path, user, pwd, timeout):
    conn = (http.client.HTTPSConnection(host, port, timeout=timeout,
                                        context=ssl._create_unverified_context())
            if use_ssl else http.client.HTTPConnection(host, port, timeout=timeout))
    token = base64.b64encode("{}:{}".format(user, pwd).encode()).decode()
    try:
        conn.request("GET", path, headers={"Authorization": "Basic " + token})
        resp = conn.getresponse()
        resp.read(1024)
        return resp.status != 401
    finally:
        conn.close()


def check_ftp(host, port, user, pwd, timeout):
    ftp = ftplib.FTP()
    try:
        ftp.connect(host, port, timeout=timeout)
        ftp.login(user, pwd)
        return True
    except (ftplib.error_perm, EOFError, OSError):
        return False
    finally:
        try:
            ftp.quit()
        except Exception:
            pass


def main():
    ap = argparse.ArgumentParser(description="OpenPen authorized service login audit")
    ap.add_argument("--service", choices=("http-basic", "https-basic", "ftp"), default="http-basic")
    ap.add_argument("--host", required=True)
    ap.add_argument("--port", type=int)
    ap.add_argument("--path", default="/")
    ap.add_argument("--users", required=True, help="username wordlist")
    ap.add_argument("--passwords", required=True, help="password wordlist")
    ap.add_argument("--delay", type=float, default=0.2)
    ap.add_argument("--timeout", type=float, default=3.0)
    ap.add_argument("--max-attempts", type=int, default=MAX_ATTEMPTS)
    args = ap.parse_args()

    if args.max_attempts < 1 or args.max_attempts > MAX_ATTEMPTS:
        ap.error("max-attempts must be between 1 and {}".format(MAX_ATTEMPTS))
    if args.delay < 0.05:
        ap.error("delay must be >= 0.05 seconds")

    users = read_lines(args.users)[:10]
    passwords = read_lines(args.passwords)
    if not users or not passwords:
        ap.error("user and password wordlists must not be empty")

    port = args.port or {"http-basic": 80, "https-basic": 443, "ftp": 21}[args.service]
    check = (check_ftp if args.service == "ftp" else
             (lambda u, p: check_http(args.host, port, args.service == "https-basic",
                                      args.path, u, p, args.timeout)))
    tried = 0
    start = time.monotonic()
    for user in users:
        for pwd in passwords:
            tried += 1
            try:
                if check(user, pwd):
                    print("[+] VALID CREDENTIALS ({}://{}:{}) user={} pass={}".format(
                        args.service, args.host, port, user, pwd))
                    return 0
            except Exception as exc:
                print("[-] Connection error: {}".format(type(exc).__name__))
                return 2
            if tried >= args.max_attempts:
                print("[-] Attempt cap ({}) reached.".format(tried))
                return 1
            time.sleep(args.delay)
    print("[-] No valid credentials in {} attempts ({:.1f}s).".format(tried, time.monotonic() - start))
    return 1


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        print("\n[-] Interrupted.")
        sys.exit(130)
