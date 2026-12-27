#!/bin/sh
''':'
exec python3 "$0" "$@"
'''
"""OpenPen :: localhost-only phishing-awareness simulation with live terminal feed.

Generic, clearly labelled training scenarios (no real brand logos, no exact
site clones, no external binding, no email delivery, no credential forwarding).
Demo submissions are printed live to the terminal and saved locally (0600).
"""
import argparse
import html
import json
import os
import ssl
import subprocess
import sys
import tempfile
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs

BANNER = (
    '<div style="background:#7a1010;color:#fff;padding:12px 10px;font:bold 14px sans-serif;'
    'text-align:center;border-bottom:4px solid #ffcc00;letter-spacing:.4px">'
    '⚠ AUTHORIZED SECURITY AWARENESS SIMULATION — DO NOT ENTER REAL PASSWORDS ⚠'
    '</div>'
)

# Generic category templates: inspired by common login experiences, never brand clones.
SCENARIOS = {
    "gaming": ("Gaming Account Portal", "#7b3fe4", "gaming / Roblox-like category",
               "Game username", "Check that a gaming login page is on the official domain before signing in."),
    "code": ("Developer Account Portal", "#24292f", "developer / GitHub-like category",
             "Developer username", "Verify git remote URLs and OAuth consent screens before approving access."),
    "video": ("Video Creator Portal", "#cc0000", "video / YouTube-like category",
              "Channel or account", "Watch for lookalike 'creator verification' pages asking for your password."),
    "streaming": ("Streaming Service Portal", "#e50914", "streaming / Netflix-like category",
                  "Account email", "Never pay subscription or login fees through a link in a text message."),
    "music": ("Music Streaming Portal", "#1db954", "music / Spotify-like category",
              "Account email", "Use a password manager; it will refuse to autofill on a lookalike domain."),
    "email": ("Webmail Sign-In", "#1a73e8", "email / webmail category",
              "Email address", "Your inbox is the reset key to every account — enable MFA and inspect links."),
    "social": ("Social Network Sign-In", "#1877f2", "social media category",
               "Username or email", "Be skeptical of urgent 'account locked' messages sent via DM or email."),
    "corporate": ("Company SSO / VPN Portal", "#0b5394", "corporate SSO category",
                  "Work email", "Corporate MFA prompts can be triggered by attackers — never approve unexpected ones."),
    "wifi": ("Captive Wi-Fi Access Portal", "#00897b", "public Wi-Fi captive portal",
             "Portal username", "Free public Wi-Fi portals should never ask for your corporate or personal password."),
    "delivery": ("Package Delivery Notice", "#d97706", "package tracking category",
                 "Tracking / account ID", "Hover over tracking links and confirm the carrier's real domain first."),
}


def render_page(title, accent, label, scenario, port, https):
    scheme = "https" if https else "http"
    return """<!doctype html><html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>{title} — Training Simulation</title></head>
<body style="margin:0;background:#eef1f6;font-family:system-ui,-apple-system,sans-serif;color:#1c2430">
{banner}
<div style="max-width:420px;margin:36px auto;background:#fff;border-radius:12px;
box-shadow:0 8px 28px rgba(0,0,0,.12);overflow:hidden">
<div style="background:{accent};height:6px"></div>
<div style="padding:26px 26px 22px">
<div style="font:700 11px monospace;color:#8a94a6;letter-spacing:1px">OPENPEN AWARENESS LAB · {scenario}</div>
<h1 style="margin:10px 0 6px;font-size:22px">{title}</h1>
<p style="margin:0 0 18px;color:#5b6573;font-size:14px">Generic training layout — not affiliated with any real service.</p>
<form method="POST" action="/submit">
<label style="display:block;margin:0 0 6px;font-weight:600;font-size:14px">{label}</label>
<input name="username" type="text" required autocomplete="off"
  style="width:100%;padding:11px 12px;margin-bottom:14px;border:1px solid #cfd6e0;border-radius:7px;box-sizing:border-box;font-size:15px">
<label style="display:block;margin:0 0 6px;font-weight:600;font-size:14px">Demo password</label>
<input name="password" type="password" required autocomplete="off"
  style="width:100%;padding:11px 12px;border:1px solid #cfd6e0;border-radius:7px;box-sizing:border-box;font-size:15px">
<button type="submit" style="margin-top:18px;width:100%;padding:12px;background:{accent};
color:#fff;border:0;border-radius:7px;font-weight:700;font-size:15px;cursor:pointer">Continue (Simulation)</button>
</form>
<p style="font-size:11px;color:#8892a2;margin-top:16px;text-align:center">
Local only: {scheme}://127.0.0.1:{port} · Nothing leaves this device
</p>
</div></div></body></html>""".format(title=html.escape(title), banner=BANNER, accent=accent,
                                     label=html.escape(label), scenario=html.escape(scenario),
                                     port=port, scheme=scheme)


def render_result(username, tip):
    return """<!doctype html><html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>Simulation Result</title></head>
<body style="margin:0;background:#eef1f6;font-family:system-ui,-apple-system,sans-serif;color:#1c2430">
{banner}
<div style="max-width:460px;margin:36px auto;background:#fff;border-radius:12px;
box-shadow:0 8px 28px rgba(0,0,0,.12);padding:26px">
<div style="font-size:22px;font-weight:700;color:#147a3d">✓ Simulation complete</div>
<p style="color:#5b6573;font-size:14px">No real account was accessed and no data left this device.</p>
<p style="font-size:14px">Submitted demo username: <code>{user}</code></p>
<div style="background:#f2f7f2;border-left:4px solid #147a3d;padding:12px 14px;border-radius:6px;margin-top:16px">
<strong style="font-size:13px">Awareness takeaway</strong>
<p style="margin:6px 0 0;font-size:14px;color:#334">{tip}</p></div>
<p style="font-size:12px;color:#8892a2;margin-top:16px">This demo entry is shown live in your OpenPen terminal and logged locally.</p>
</div></body></html>""".format(banner=BANNER, user=html.escape(username), tip=html.escape(tip))


def print_live_capture(n, entry):
    line = "─" * 59
    prefix = "┌─ LIVE CAPTURE #{} ".format(n)
    print("\n" + prefix + line[:max(0, 59 - len(prefix))] + "┐")
    print("│  Time     : {}".format(entry["timestamp"]))
    print("│  Scenario : {} ({})".format(entry["scenario"], entry["template"]))
    print("│  Username : {}".format(entry["username"]))
    print("│  Password : {}   [DEMO ENTRY ONLY]".format(entry["demo_password"]))
    print("│  Client   : {}".format(entry["client"]))
    print("└" + "─" * 59 + "┘")
    sys.stdout.flush()


def make_self_signed(cert_path, key_path):
    try:
        if subprocess.run(["openssl", "version"], stdout=subprocess.DEVNULL,
                          stderr=subprocess.DEVNULL).returncode != 0:
            return False
        cmd = ["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes",
               "-keyout", key_path, "-out", cert_path, "-days", "1",
               "-subj", "/CN=127.0.0.1",
               "-addext", "subjectAltName=IP:127.0.0.1,DNS:localhost"]
        res = subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return res.returncode == 0
    except OSError:
        return False


def main():
    ap = argparse.ArgumentParser(description="OpenPen localhost awareness simulation")
    ap.add_argument("--port", type=int, default=8080)
    ap.add_argument("--template", choices=sorted(SCENARIOS), default="gaming")
    ap.add_argument("--log", required=True, help="local JSONL capture log")
    ap.add_argument("--https", action="store_true", help="serve over local self-signed HTTPS")
    ap.add_argument("--no-live", action="store_true", help="suppress live terminal capture feed")
    args = ap.parse_args()
    if not (1024 <= args.port <= 65535):
        ap.error("--port must be between 1024 and 65535")

    log_path = os.path.abspath(args.log)
    os.makedirs(os.path.dirname(log_path), exist_ok=True)
    fd = os.open(log_path, os.O_CREAT | os.O_APPEND | os.O_WRONLY, 0o600)
    os.close(fd)
    os.chmod(log_path, 0o600)

    title, accent, scenario_name, label, tip = SCENARIOS[args.template]
    scheme = "http"
    ssl_ctx = None
    tmpdir = None
    if args.https:
        tmpdir = tempfile.mkdtemp(prefix="openpen-tls-")
        cert, key = os.path.join(tmpdir, "cert.pem"), os.path.join(tmpdir, "key.pem")
        if make_self_signed(cert, key):
            ssl_ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
            ssl_ctx.load_cert_chain(cert, key)
            scheme = "https"
            os.chmod(key, 0o600)
        else:
            print("[!] openssl unavailable; falling back to http://127.0.0.1")
            args.https = False
            os.rmdir(tmpdir)
            tmpdir = None

    captures = [0] if os.path.getsize(log_path) == 0 else [
        sum(1 for _ in open(log_path, encoding="utf-8", errors="replace"))]

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, fmt, *a):
            pass  # keep terminal clean for the live capture feed

        def _send(self, body):
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("X-Content-Type-Options", "nosniff")
            self.end_headers()
            self.wfile.write(body)

        def do_GET(self):
            self._send(render_page(title, accent, label, scenario_name,
                                   args.port, bool(ssl_ctx)).encode("utf-8"))

        def do_POST(self):
            length = min(int(self.headers.get("Content-Length", "0") or 0), 8192)
            data = parse_qs(self.rfile.read(length).decode("utf-8", "replace"), keep_blank_values=True)
            user = data.get("username", [""])[0][:200]
            pwd = data.get("password", [""])[0][:200]
            entry = {
                "timestamp": datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S UTC"),
                "template": args.template,
                "scenario": title,
                "username": user,
                "demo_password": pwd,
                "client": self.client_address[0],
            }
            with open(log_path, "a", encoding="utf-8") as fh:
                fh.write(json.dumps(entry) + "\n")
            captures[0] += 1
            if not args.no_live:
                print_live_capture(captures[0], entry)
            self._send(render_result(user, tip).encode("utf-8"))

    server = ThreadingHTTPServer(("127.0.0.1", args.port), Handler)
    if ssl_ctx:
        server.socket = ssl_ctx.wrap_socket(server.socket, server_side=True)
    print("\n[*] Training simulation LIVE at {}://127.0.0.1:{}".format(scheme, args.port))
    print("[*] Scenario : {} ({})".format(title, args.template))
    print("[*] Live feed: {} | Log: {} (0600)".format("ON" if not args.no_live else "OFF", log_path))
    print("[*] Bound to 127.0.0.1 ONLY. Press Ctrl-C to stop.\n")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
        if tmpdir:
            for f in os.listdir(tmpdir):
                os.remove(os.path.join(tmpdir, f))
            os.rmdir(tmpdir)
        print("\n[*] Simulation stopped. Total demo submissions this session: {}".format(captures[0]))
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        sys.exit(130)
