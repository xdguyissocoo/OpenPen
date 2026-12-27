#!/bin/sh
''':'
exec python3 "$0" "$@"
'''
"""OpenPen :: defensive URL masking / typosquat inspector."""
import argparse
import ipaddress
import re
import sys
from urllib.parse import unquote, urlparse

OFFICIAL = {
    "roblox": "roblox.com", "github": "github.com", "youtube": "youtube.com",
    "netflix": "netflix.com", "spotify": "spotify.com", "google": "google.com",
    "microsoft": "microsoft.com", "apple": "apple.com", "paypal": "paypal.com",
    "amazon": "amazon.com", "instagram": "instagram.com", "facebook": "facebook.com",
    "tiktok": "tiktok.com", "discord": "discord.com", "steam": "steampowered.com",
    "cloudflare": "cloudflare.com", "whatsapp": "whatsapp.com",
}
SHORTENERS = {"bit.ly", "tinyurl.com", "t.co", "goo.gl", "rb.gy", "shorturl.at", "cutt.ly", "is.gd"}
LURES = ("login", "signin", "verify", "account", "update", "secure", "cloudflare",
         "unlock", "billing", "suspended", "warning")


def inspect(raw):
    findings = []
    score = 0
    u = urlparse(raw)
    host = (u.hostname or "").lower()
    netloc = u.netloc.lower()
    path = unquote(u.path + "?" + u.query).lower()

    if not u.scheme:
        findings.append(("HIGH", "No URL scheme — add https:// explicitly before visiting.")); score += 20
    elif u.scheme != "https":
        findings.append(("MED", "Uses {} instead of HTTPS; traffic is not encrypted.".format(u.scheme))); score += 15

    if "@" in netloc:
        left, _, right = netloc.rpartition("@")
        findings.append(("HIGH", "Userinfo '@' trick: displayed text '{}' actually connects to '{}'.".format(left, right)))
        score += 45

    if not host:
        findings.append(("HIGH", "Could not parse a hostname.")); score += 30
        return score, findings, "SUSPICIOUS"

    if "xn--" in host or any(ord(c) > 127 for c in host):
        findings.append(("HIGH", "Punycode / non-ASCII characters (IDN homograph lookalike).")); score += 35

    try:
        ip = ipaddress.ip_address(host)
        findings.append(("HIGH", "Host is a raw IP address ({}), not a named domain.".format(ip))); score += 30
    except ValueError:
        pass

    parts = host.split(".")
    if len(parts) >= 4:
        findings.append(("MED", "{} subdomain levels; the real site is the last two labels ({}).".format(
            len(parts) - 1, ".".join(parts[-2:])))); score += 15

    reg = ".".join(parts[-2:]) if len(parts) >= 2 else host
    if reg in SHORTENERS:
        findings.append(("MED", "URL shortener ({}) hides the real destination.".format(reg))); score += 20

    for brand, official in OFFICIAL.items():
        if brand in host:
            if host == official or host.endswith("." + official):
                findings.append(("OK", "Host matches the official {} domain ({}).".format(brand, official)))
            else:
                findings.append(("HIGH", "Contains '{}' but is NOT the official domain ({}).".format(brand, official)))
                score += 40
            break

    # Common lookalike character substitutions (rn->m, 0->o, 1->l/i).
    deob = host.translate(str.maketrans({"0": "o", "1": "l", "3": "e", "5": "s"})).replace("rn", "m")
    if deob != host:
        findings.append(("MED", "Possible character substitution (0/o, 1/l, rn/m) in hostname.")); score += 18

    if "--" in host:
        findings.append(("LOW", "Hyphen-heavy hostname is common in lookalike domains.")); score += 8

    lures = [w for w in LURES if w in host or w in path]
    if lures:
        findings.append(("LOW", "Social-engineering keywords in URL: {}.".format(", ".join(lures[:5]))))
        score += 6

    if "%" in u.path or "%" in u.query:
        findings.append(("LOW", "Percent-encoded characters can disguise the real path.")); score += 8

    if u.port and u.port not in (80, 443):
        findings.append(("LOW", "Non-standard port {} in URL.".format(u.port))); score += 6

    verdict = "SAFE-LOOKING" if score == 0 else ("CAUTION" if score < 35 else "HIGH RISK")
    return min(score, 100), findings, verdict


def main():
    ap = argparse.ArgumentParser(description="OpenPen defensive URL masking / typosquat check")
    ap.add_argument("url", nargs="?", help="URL to inspect (or read from stdin)")
    args = ap.parse_args()
    raw = (args.url or sys.stdin.read().strip()).strip()
    if not raw:
        ap.error("provide a URL")
    if not raw.startswith(("http://", "https://")):
        raw = "https://" + raw
    score, findings, verdict = inspect(raw)
    print("\n  OpenPen URL Masking Inspector")
    print("  " + "─" * 52)
    print("  URL     : {}".format(raw))
    print("  Verdict : {} (risk {}/100)".format(verdict, score))
    print("  " + "─" * 52)
    for level, text in findings:
        print("  [{:4s}] {}".format(level, text))
    if not findings:
        print("  [ OK ] No obvious masking or lookalike patterns detected.")
    print("  " + "─" * 52)
    print("  Tip: Open links by typing the official domain yourself, not via DM/email.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
