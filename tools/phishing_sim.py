#!/bin/sh
''':'
exec python3 "$0" "$@"
'''
"""OpenPen :: localhost-only security awareness simulation.

Serves an explicitly labelled training page on 127.0.0.1 and records demo
submissions to a local file for awareness review. No external binding,
no real brand impersonation, no email delivery, no credential forwarding.
"""
import argparse
import html
import json
import os
import sys
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs

TRAINING_BANNER = (
    '<div style="background:#7a1010;color:#fff;padding:12px;font:bold 14px sans-serif;'
    'text-align:center;border-bottom:4px solid #ffcc00">'
    'AUTHORIZED SECURITY AWARENESS SIMULATION &mdash; DO NOT ENTER REAL PASSWORDS'
    '</div>'
)

TEMPLATES = {
    "login": ("Account Verification (Training)",
              "This is a local training page used to teach phishing awareness."),
    "wifi": ("Wi-Fi Access Portal (Training)",
             "This is a local training page used to teach captive-portal risks."),
    "delivery": ("Package Notice (Training)",
                 "This is a local training page used to teach link-verification habits."),
}


def page(title, description, template):
    return """<!doctype html><html><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>{title}</title></head><body style="margin:0;background:#f4f4f6;font-family:sans-serif">
{banner}
<div style="max-width:420px;margin:40px auto;background:#fff;padding:24px;border-radius:8px;
box-shadow:0 2px 10px #ccc">
<h2 style="margin-top:0">{title}</h2>
<p style="color:#444">{desc}</p>
<form method="POST" action="/submit">
<label style="display:block;margin:12px 0 4px;font-weight:bold">Username / Email</label>
<input name="username" type="text" required style="width:100%;padding:9px;box-sizing:border-box">
<label style="display:block;margin:12px 0 4px;font-weight:bold">Demo password</label>
<input name="password" type="password" required style="width:100%;padding:9px;box-sizing:border-box">
<button type="submit" style="margin-top:16px;width:100%;padding:10px;background:#1a4d8f;
color:#fff;border:0;border-radius:4px;font-weight:bold;cursor:pointer">Submit (Simulation)</button>
</form>
<p style="font-size:12px;color:#777;margin-top:16px">Template: {tpl} &middot; Bound to 127.0.0.1 only.
Nothing is transmitted off this device.</p>
</div></body></html>""".format(title=html.escape(title), banner=TRAINING_BANNER,
                                 desc=html.escape(description), tpl=html.escape(template))


def result_page(username):
    return """<!doctype html><html><head><meta charset="utf-8"><title>Simulation Result</title></head>
<body style="margin:0;background:#f4f4f6;font-family:sans-serif">{banner}
<div style="max-width:460px;margin:40px auto;background:#fff;padding:24px;border-radius:8px">
<h2 style="color:#1a6b2a">Simulation complete</h2>
<p>No real account was accessed and no data left this device.</p>
<p>Submitted demo username: <code>{user}</code></p>
<h3>Awareness takeaway</h3>
<ul><li>Check the URL bar and scheme before entering credentials.</li>
<li>Be wary of pages asking for passwords after an unexpected link or popup.</li>
<li>Use a password manager: it will not autofill on lookalike domains.</li>
<li>Enable multi-factor authentication on every important account.</li></ul>
<p style="font-size:12px;color:#777">The entry was logged locally in OpenPen's training log.</p>
</div></body></html>""".format(banner=TRAINING_BANNER, user=html.escape(username))


def main():
    ap = argparse.ArgumentParser(description="OpenPen localhost phishing-awareness simulator")
    ap.add_argument("--port", type=int, default=8080)
    ap.add_argument("--template", choices=sorted(TEMPLATES), default="login")
    ap.add_argument("--log", required=True, help="local capture log path")
    args = ap.parse_args()
    if not (1024 <= args.port <= 65535):
        ap.error("--port must be between 1024 and 65535")

    log_path = os.path.abspath(args.log)
    os.makedirs(os.path.dirname(log_path), exist_ok=True)
    fd = os.open(log_path, os.O_CREAT | os.O_APPEND | os.O_WRONLY, 0o600)
    os.close(fd)
    os.chmod(log_path, 0o600)
    title, desc = TEMPLATES[args.template]

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, fmt, *a):
            sys.stderr.write("[sim] %s - %s\n" % (self.address_string(), fmt % a))

        def do_GET(self):
            body = page(title, desc, args.template).encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(body)

        def do_POST(self):
            length = int(self.headers.get("Content-Length", "0") or 0)
            length = min(length, 8192)
            raw = self.rfile.read(length).decode("utf-8", "replace")
            data = parse_qs(raw, keep_blank_values=True)
            user = data.get("username", [""])[0][:200]
            pwd = data.get("password", [""])[0][:200]
            entry = {
                "timestamp": datetime.now(timezone.utc).isoformat(),
                "template": args.template,
                "username": user,
                "demo_password": pwd,
                "note": "local simulated training submission",
            }
            with open(log_path, "a", encoding="utf-8") as fh:
                fh.write(json.dumps(entry) + "\n")
            body = result_page(user).encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(body)

    # Explicitly bind to loopback only.
    server = ThreadingHTTPServer(("127.0.0.1", args.port), Handler)
    print("[*] Training simulation running at http://127.0.0.1:{} (template: {})".format(
        args.port, args.template))
    print("[*] Captures logged locally to {} (mode 0600). Press Ctrl-C to stop.".format(log_path))
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\n[*] Simulation stopped.")
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
