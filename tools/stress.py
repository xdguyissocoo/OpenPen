#!/bin/sh
''':'
exec python3 "$0" "$@"
'''
"""OpenPen :: bounded authorized load/stress test (single source, no spoofing).

Safety limits: max 120 seconds, max 100 workers, max 200000 requests.
For testing your own server's resilience only. Never use against third parties.
"""
import argparse
import http.client
import json
import socket
import ssl
import statistics
import sys
import threading
import time
from urllib.parse import urlparse

MAX_DURATION = 120
MAX_WORKERS = 100
MAX_REQUESTS = 200000


class Stats:
    def __init__(self):
        self.lock = threading.Lock()
        self.requests = 0
        self.ok = 0
        self.failed = 0
        self.statuses = {}
        self.latencies = []
        self.bytes_recv = 0
        self.errors = {}

    def record(self, status=None, latency=0.0, nbytes=0, error=None):
        with self.lock:
            self.requests += 1
            if status is not None:
                self.statuses[status] = self.statuses.get(status, 0) + 1
                if 200 <= status < 400:
                    self.ok += 1
                else:
                    self.failed += 1
            else:
                self.failed += 1
                key = error or "error"
                self.errors[key] = self.errors.get(key, 0) + 1
            if len(self.latencies) < 5000:
                self.latencies.append(latency)
            self.bytes_recv += nbytes


def http_once(parsed, method, timeout):
    if parsed.scheme == "https":
        conn = http.client.HTTPSConnection(parsed.hostname, parsed.port or 443,
                                           timeout=timeout, context=ssl._create_unverified_context())
    else:
        conn = http.client.HTTPConnection(parsed.hostname, parsed.port or 80, timeout=timeout)
    path = parsed.path or "/"
    if parsed.query:
        path += "?" + parsed.query
    try:
        conn.request(method, path, headers={
            "Host": parsed.netloc,
            "User-Agent": "OpenPen-Authorized-LoadTest/1.0",
            "Connection": "close",
        })
        resp = conn.getresponse()
        body = resp.read(65536)
        return resp.status, len(body)
    finally:
        conn.close()


def tcp_once(host, port, timeout):
    with socket.create_connection((host, port), timeout=timeout):
        return 200, 0


def main():
    ap = argparse.ArgumentParser(description="OpenPen authorized load test")
    ap.add_argument("--mode", choices=("http", "tcp"), default="http")
    ap.add_argument("--url", help="target URL for http mode")
    ap.add_argument("--host", help="target host for tcp mode")
    ap.add_argument("--port", type=int, help="target port for tcp mode")
    ap.add_argument("--method", default="GET", choices=("GET", "HEAD", "POST"))
    ap.add_argument("--workers", type=int, default=10)
    ap.add_argument("--duration", type=int, default=10)
    ap.add_argument("--max-requests", type=int, default=MAX_REQUESTS)
    ap.add_argument("--rate", type=int, default=0, help="global requests/sec cap (0 = uncapped within workers)")
    ap.add_argument("--timeout", type=float, default=3.0)
    args = ap.parse_args()

    if args.duration < 1 or args.duration > MAX_DURATION:
        ap.error("duration must be between 1 and {} seconds".format(MAX_DURATION))
    if args.workers < 1 or args.workers > MAX_WORKERS:
        ap.error("workers must be between 1 and {}".format(MAX_WORKERS))
    if args.max_requests < 1 or args.max_requests > MAX_REQUESTS:
        ap.error("max-requests must be between 1 and {}".format(MAX_REQUESTS))

    parsed = None
    if args.mode == "http":
        if not args.url:
            ap.error("--url is required in http mode")
        parsed = urlparse(args.url)
        if parsed.scheme not in ("http", "https") or not parsed.hostname:
            ap.error("--url must be a valid http(s) URL")
    else:
        if not args.host or not args.port:
            ap.error("--host and --port are required in tcp mode")

    stats = Stats()
    stop = threading.Event()
    start = time.monotonic()
    rate_lock = threading.Lock()
    next_slot = [start]
    interval = 1.0 / args.rate if args.rate > 0 else 0.0

    def worker():
        while not stop.is_set():
            with stats.lock:
                if stats.requests >= args.max_requests:
                    stop.set()
                    return
            if interval > 0:
                with rate_lock:
                    now = time.monotonic()
                    if now < next_slot[0]:
                        time.sleep(next_slot[0] - now)
                        now = time.monotonic()
                    next_slot[0] = max(now, next_slot[0]) + interval
            t0 = time.monotonic()
            try:
                if args.mode == "http":
                    status, nbytes = http_once(parsed, args.method, args.timeout)
                else:
                    status, nbytes = tcp_once(args.host, args.port, args.timeout)
                stats.record(status=status, latency=time.monotonic() - t0, nbytes=nbytes)
            except Exception as exc:
                stats.record(latency=time.monotonic() - t0, error=type(exc).__name__)
            if time.monotonic() - start >= args.duration:
                stop.set()

    threads = [threading.Thread(target=worker, daemon=True) for _ in range(args.workers)]
    print("[*] Starting authorized load test: {} workers, {}s max, cap {} requests".format(
        args.workers, args.duration, args.max_requests))
    for th in threads:
        th.start()
    try:
        while time.monotonic() - start < args.duration and not stop.is_set():
            time.sleep(0.2)
        stop.set()
        for th in threads:
            th.join(timeout=2)
    except KeyboardInterrupt:
        stop.set()
        print("\n[*] Stopped by operator.")
        for th in threads:
            th.join(timeout=2)

    elapsed = max(time.monotonic() - start, 0.001)
    lat = sorted(stats.latencies)
    p95 = lat[int(len(lat) * 0.95)] if lat else 0.0
    print("\n=== Load test summary ===")
    print(json.dumps({
        "elapsed_s": round(elapsed, 2),
        "requests": stats.requests,
        "success": stats.ok,
        "failed": stats.failed,
        "requests_per_second": round(stats.requests / elapsed, 1),
        "avg_latency_ms": round(statistics.mean(lat) * 1000, 1) if lat else 0,
        "p95_latency_ms": round(p95 * 1000, 1),
        "bytes_received": stats.bytes_recv,
        "status_codes": stats.statuses,
        "errors": stats.errors,
    }, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
