#!/bin/sh
''':'
exec python3 "$0" "$@"
'''
"""OpenPen :: hash identification and authorized wordlist recovery.

Pure Python standard library. Supports raw hex digests (MD5, SHA-1, SHA-224,
SHA-256, SHA-384, SHA-512) and NTLM (MD4). For bcrypt / crypt / GPU-backed
attacks, OpenPen delegates to hashcat or John the Ripper when installed.
"""
import argparse
import hashlib
import os
import re
import sys
import time

COMMON_SUFFIXES = ("", "1", "12", "123", "1234", "12345", "!",
                   "123!", "2024", "2025", "2026", "01", "007")
LEET = str.maketrans({"a": "4", "e": "3", "i": "1", "o": "0",
                      "s": "5", "t": "7", "A": "4", "E": "3", "I": "1",
                      "O": "0", "S": "5", "T": "7"})

PATTERNS = [
    ("bcrypt ($2a/$2b/$2y)", re.compile(r"^\$2[aby]\$\d{2}\$[./A-Za-z0-9]{53}$"), "bcrypt"),
    ("SHA-512 crypt ($6$)", re.compile(r"^\$6\$[A-Za-z0-9./]{1,16}\$[./A-Za-z0-9]{86}$"), "sha512crypt"),
    ("MD5 crypt ($1$)", re.compile(r"^\$1\$[A-Za-z0-9./]{1,8}\$[./A-Za-z0-9]{22}$"), "md5crypt"),
    ("SHA-512 (128 hex)", re.compile(r"^[0-9a-fA-F]{128}$"), "sha512"),
    ("SHA-384 (96 hex)", re.compile(r"^[0-9a-fA-F]{96}$"), "sha384"),
    ("SHA-256 (64 hex)", re.compile(r"^[0-9a-fA-F]{64}$"), "sha256"),
    ("SHA-224 (56 hex)", re.compile(r"^[0-9a-fA-F]{56}$"), "sha224"),
    ("MD5 / NTLM (32 hex)", re.compile(r"^[0-9a-fA-F]{32}$"), "md5_or_ntlm"),
    ("SHA-1 (40 hex)", re.compile(r"^[0-9a-fA-F]{40}$"), "sha1"),
]

ALGOS = {
    "md5": lambda b: hashlib.md5(b).hexdigest(),
    "sha1": lambda b: hashlib.sha1(b).hexdigest(),
    "sha224": lambda b: hashlib.sha224(b).hexdigest(),
    "sha256": lambda b: hashlib.sha256(b).hexdigest(),
    "sha384": lambda b: hashlib.sha384(b).hexdigest(),
    "sha512": lambda b: hashlib.sha512(b).hexdigest(),
    "ntlm": lambda b: md4(b.decode("utf-8", "surrogateescape").encode("utf-16le")).hex(),
}


# --- Minimal MD4 (RFC 1320) for NTLM hashes -------------------------------
def _rol(x, n):
    return ((x << n) | (x >> (32 - n))) & 0xFFFFFFFF


def _f(x, y, z): return (x & y) | (~x & z)
def _g(x, y, z): return (x & y) | (x & z) | (y & z)
def _h(x, y, z): return x ^ y ^ z


def md4(data: bytes):
    bit_len = (len(data) * 8) & 0xFFFFFFFFFFFFFFFF
    msg = bytearray(data)
    msg.append(0x80)
    while len(msg) % 64 != 56:
        msg.append(0)
    msg += bit_len.to_bytes(8, "little")
    a, b, c, d = 0x67452301, 0xefcdab89, 0x98badcfe, 0x10325476
    for off in range(0, len(msg), 64):
        X = [int.from_bytes(msg[off + i * 4: off + i * 4 + 4], "little") for i in range(16)]
        aa, bb, cc, dd = a, b, c, d
        for i in range(0, 16, 4):
            k = i
            a = _rol((a + _f(b, c, d) + X[k]) & 0xFFFFFFFF, 3)
            d = _rol((d + _f(a, b, c) + X[k + 1]) & 0xFFFFFFFF, 7)
            c = _rol((c + _f(d, a, b) + X[k + 2]) & 0xFFFFFFFF, 11)
            b = _rol((b + _f(c, d, a) + X[k + 3]) & 0xFFFFFFFF, 19)
        for i, k in enumerate((0, 4, 8, 12, 1, 5, 9, 13, 2, 6, 10, 14, 3, 7, 11, 15)):
            shift = (3, 5, 9, 13)[i % 4]
            t = (X[k] + 0x5a827999) & 0xFFFFFFFF
            if i % 4 == 0:
                a = _rol((a + _g(b, c, d) + t) & 0xFFFFFFFF, shift)
            elif i % 4 == 1:
                d = _rol((d + _g(a, b, c) + t) & 0xFFFFFFFF, shift)
            elif i % 4 == 2:
                c = _rol((c + _g(d, a, b) + t) & 0xFFFFFFFF, shift)
            else:
                b = _rol((b + _g(c, d, a) + t) & 0xFFFFFFFF, shift)
        for i, k in enumerate((0, 8, 4, 12, 2, 10, 6, 14, 1, 9, 5, 13, 3, 11, 7, 15)):
            shift = (3, 9, 11, 15)[i % 4]
            t = (X[k] + 0x6ed9eba1) & 0xFFFFFFFF
            if i % 4 == 0:
                a = _rol((a + _h(b, c, d) + t) & 0xFFFFFFFF, shift)
            elif i % 4 == 1:
                d = _rol((d + _h(a, b, c) + t) & 0xFFFFFFFF, shift)
            elif i % 4 == 2:
                c = _rol((c + _h(d, a, b) + t) & 0xFFFFFFFF, shift)
            else:
                b = _rol((b + _h(c, d, a) + t) & 0xFFFFFFFF, shift)
        a = (a + aa) & 0xFFFFFFFF
        b = (b + bb) & 0xFFFFFFFF
        c = (c + cc) & 0xFFFFFFFF
        d = (d + dd) & 0xFFFFFFFF
    return b"".join(v.to_bytes(4, "little") for v in (a, b, c, d))


def identify(h: str):
    h = h.strip()
    matches = [(name, tag) for name, rx, tag in PATTERNS if rx.match(h)]
    if not matches:
        return "Unknown hash format", []
    return ", ".join(name for name, _ in matches), [tag for _, tag in matches]


def candidates(path, mutations=True):
    seen = set()
    with open(path, "r", encoding="utf-8", errors="replace") as fh:
        for raw in fh:
            w = raw.strip("\r\n")
            if not w or w.startswith("#"):
                continue
            base = [w]
            if mutations:
                base += [w.lower(), w.upper(), w.capitalize(), w.translate(LEET)]
            for word in base:
                if word not in seen:
                    seen.add(word)
                    yield word
                if mutations:
                    for suf in COMMON_SUFFIXES[1:]:
                        for variant in (word, word.translate(LEET)):
                            cand = variant + suf
                            if cand not in seen:
                                seen.add(cand)
                                yield cand


def main():
    ap = argparse.ArgumentParser(description="OpenPen hash ID / wordlist recovery (authorized use only)")
    ap.add_argument("--hash", help="single hash string")
    ap.add_argument("--hash-file", help="file containing the hash")
    ap.add_argument("--wordlist", help="wordlist file")
    ap.add_argument("--type", choices=list(ALGOS), help="force hash algorithm")
    ap.add_argument("--salt", default="", help="salt prefix (raw text)")
    ap.add_argument("--salt-position", choices=("prefix", "suffix"), default="prefix")
    ap.add_argument("--identify-only", action="store_true")
    ap.add_argument("--check", help="verify this single password against the hash")
    ap.add_argument("--no-mutations", action="store_true")
    ap.add_argument("--max-candidates", type=int, default=500000)
    ap.add_argument("--max-time", type=int, default=120)
    args = ap.parse_args()

    h = (args.hash or "").strip()
    if args.hash_file:
        with open(args.hash_file, "r", encoding="utf-8", errors="replace") as fh:
            h = fh.readline().strip()
    if not h:
        ap.error("provide --hash or --hash-file")

    label, tags = identify(h)
    print("[*] Identified: {}".format(label))
    if args.identify_only:
        return 0

    algos = [args.type] if args.type else ([t for t in tags if t in ALGOS])
    if args.type is None and tags and tags[0] == "md5_or_ntlm":
        algos = ["md5", "ntlm"]
    if not algos:
        print("[-] No built-in algorithm for this format. Use hashcat or john (install via module 8).")
        return 1

    salt = args.salt.encode("utf-8", "surrogateescape")
    def digest(algo, word):
        pw = word.encode("utf-8", "surrogateescape")
        data = salt + pw if args.salt_position == "prefix" else pw + salt
        return ALGOS[algo](data)

    target = h.lower()
    if args.check:
        for algo in algos:
            if digest(algo, args.check) == target:
                print("[+] CRACKED ({}): {}".format(algo, args.check))
                return 0
        print("[-] Password does not match.")
        return 1

    if not args.wordlist or not os.path.isfile(args.wordlist):
        ap.error("--wordlist must point to an existing file")

    start = time.time()
    tried = 0
    for word in candidates(args.wordlist, not args.no_mutations):
        tried += 1
        for algo in algos:
            if digest(algo, word) == target:
                print("[+] CRACKED [{}] password: {}".format(algo, word))
                print("[*] Tried {} candidates in {:.1f}s".format(tried, time.time() - start))
                return 0
        if tried >= args.max_candidates or (time.time() - start) >= args.max_time:
            break
    print("[-] Not found ({} candidates, {:.1f}s).".format(tried, time.time() - start))
    print("    Tip: try a larger wordlist, hashcat/john, or raise --max-candidates.")
    return 1


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        print("\n[-] Interrupted.")
        sys.exit(130)
