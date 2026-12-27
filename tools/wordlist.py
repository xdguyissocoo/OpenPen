#!/bin/sh
''':'
exec python3 "$0" "$@"
'''
"""OpenPen :: authorized wordlist / candidate-password generator."""
import argparse
import itertools
import sys

LEET = str.maketrans({"a": "4", "e": "3", "i": "1", "o": "0",
                      "s": "5", "t": "7", "A": "4", "E": "3", "I": "1",
                      "O": "0", "S": "5", "T": "7"})


def generate(words, min_digits=0, max_digits=4, leet=True, case=True, cap=200000):
    seen = set()
    digits = ["".join(p) for n in range(min_digits, max_digits + 1)
              for p in itertools.product("0123456789", repeat=n)]
    for raw in words:
        w = raw.strip()
        if not w or w.startswith("#"):
            continue
        forms = {w}
        if case:
            forms |= {w.lower(), w.upper(), w.capitalize()}
        if leet:
            forms |= {f.translate(LEET) for f in list(forms)}
        for f in forms:
            for d in digits:
                for cand in (f + d, d + f):
                    if cand not in seen:
                        seen.add(cand)
                        yield cand
                        if len(seen) >= cap:
                            return


def main():
    ap = argparse.ArgumentParser(description="OpenPen wordlist generator (own lab / authorized tests)")
    ap.add_argument("-w", "--words", help="comma-separated base words (e.g. admin,root,company)")
    ap.add_argument("-i", "--input", help="file with one base word per line")
    ap.add_argument("-o", "--output", required=True, help="output wordlist path")
    ap.add_argument("--min-digits", type=int, default=0)
    ap.add_argument("--max-digits", type=int, default=3)
    ap.add_argument("--no-leet", action="store_true")
    ap.add_argument("--no-case", action="store_true")
    ap.add_argument("--cap", type=int, default=100000)
    args = ap.parse_args()

    words = []
    if args.words:
        words += args.words.split(",")
    if args.input:
        with open(args.input, "r", encoding="utf-8", errors="replace") as fh:
            words += fh.readlines()
    if not words:
        ap.error("provide --words or --input")

    count = 0
    with open(args.output, "w", encoding="utf-8") as out:
        for cand in generate(words, args.min_digits, args.max_digits,
                             not args.no_leet, not args.no_case, args.cap):
            out.write(cand + "\n")
            count += 1
    print("[+] Wrote {} candidates to {}".format(count, args.output))
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        print("\n[-] Interrupted.")
        sys.exit(130)
