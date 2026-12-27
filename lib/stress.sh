#!/usr/bin/env bash
# OpenPen :: authorized load / resilience testing (single-source, capped)

stress_http() {
    section "Authorized HTTP load / resilience test"
    if ! openpen_auth_gate "Load / stress test" "HTTP endpoint"; then pause; return; fi
    prompt_default "Target URL (http://... or https://...)" "http://127.0.0.1/" url
    # Extract host from URL and validate private/authorized.
    local host
    host="$(python3 - "$url" <<'PY'
import sys
from urllib.parse import urlparse
p = urlparse(sys.argv[1])
print(p.hostname or "")
PY
)"
    check_target_authorization "$host" || { pause; return; }
    prompt_default "Duration (seconds, 1-60)" "10" dur
    valid_int "$dur" 1 60 || { err "Duration must be 1-60s."; pause; return; }
    prompt_default "Concurrency / workers (1-50)" "8" workers
    valid_int "$workers" 1 50 || { err "Workers must be 1-50."; pause; return; }
    prompt_default "Global rate cap (req/s, 0 = uncapped)" "0" rate
    valid_int "$rate" 0 1000 || { err "Invalid rate."; pause; return; }

    printf '\n%s[!] Load test preview: %s -> %s for %ss (%s workers, rate cap %s)%s\n' \
        "${C_YELLOW}" "$url" "${dur}s" "$dur" "$workers" "${rate:-0}" "${C_RESET}"
    confirm "Start load test" || { warn "Cancelled."; pause; return; }

    if have_cmd wrk; then
        wrk -t"$workers" -c"$workers" -d"${dur}s" -R"${rate:-0}" "$url"
    elif have_cmd ab; then
        local total=$(( dur * workers * 10 ))
        (( total > 5000 )) && total=5000
        ab -c "$workers" -n "$total" -s 3 "$url"
    else
        python3 "${OPENPEN_HOME}/tools/stress.py" --mode http --url "$url" \
            --workers "$workers" --duration "$dur" --rate "$rate" --timeout 3
    fi
    openpen_log "LOAD TEST" "url=${url} duration=${dur}s workers=${workers}"
    pause
}

stress_tcp() {
    section "Authorized TCP connect load test"
    if ! openpen_auth_gate "TCP connect load test" "target host:port"; then pause; return; fi
    prompt_default "Target host" "127.0.0.1" host
    check_target_authorization "$host" || { pause; return; }
    prompt_default "Target port" "80" port
    valid_int "$port" 1 65535 || { err "Invalid port."; pause; return; }
    prompt_default "Duration (seconds, 1-60)" "10" dur
    valid_int "$dur" 1 60 || { err "Duration must be 1-60s."; pause; return; }
    prompt_default "Workers (1-50)" "8" workers
    valid_int "$workers" 1 50 || { err "Workers must be 1-50."; pause; return; }
    confirm "Start TCP load test on ${host}:${port}" || { warn "Cancelled."; pause; return; }
    python3 "${OPENPEN_HOME}/tools/stress.py" --mode tcp --host "$host" --port "$port" \
        --workers "$workers" --duration "$dur" --timeout 3
    openpen_log "TCP LOAD TEST" "host=${host} port=${port} duration=${dur}s"
    pause
}

stress_info() {
    section "Load test safety limits"
    cat <<'EOF'
  OpenPen load testing is for YOUR OWN server / lab or an explicitly
  authorized engagement only. Built-in guardrails:

  • Single source only — no botnets, no IP spoofing, no amplification/reflection.
  • Private/loopback targets by default; public targets require a second
    explicit written-permission confirmation.
  • Built-in engine caps: 120s max, 100 workers, 200,000 requests.
  • Menu caps: 60s max, 50 workers, optional global requests/sec cap.
  • Every run is logged to logs/session.log with timestamp and target.

EOF
    pause
}

menu_stress() {
    while true; do
        section "04  LOAD / STRESS TESTING (AUTHORIZED)"
        printf '  %s1)%s HTTP load test (wrk / ab / built-in Python)\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s2)%s TCP connect load test (built-in Python)\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s3)%s Safety limits & rules\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s0)%s Back to main menu\n' "${C_YELLOW}" "${C_RESET}"
        prompt_default "Choose" "0" c
        case "$c" in
            1) stress_http ;;
            2) stress_tcp ;;
            3) stress_info ;;
            0) return ;;
            *) err "Invalid choice." ;;
        esac
    done
}
