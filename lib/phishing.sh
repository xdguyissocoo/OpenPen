#!/usr/bin/env bash
# OpenPen :: localhost-only phishing awareness simulation (generic scenarios)

PHISH_SCENARIOS=(
    "gaming:Gaming portal (Roblox-like category)"
    "code:Developer portal (GitHub-like category)"
    "video:Video platform (YouTube-like category)"
    "streaming:Streaming portal (Netflix-like category)"
    "music:Music portal (Spotify-like category)"
    "email:Webmail sign-in"
    "social:Social network sign-in"
    "corporate:Company SSO / VPN"
    "wifi:Captive Wi-Fi portal"
    "delivery:Package delivery notice"
)

phish_info() {
    section "Phishing awareness simulation — how it works"
    cat <<'EOF'
  Train yourself / your team to spot phishing attempts with generic,
  clearly labelled login layouts running on YOUR OWN DEVICE.

  • Binds to 127.0.0.1 ONLY — never exposed to your network or the internet.
  • Generic category layouts (gaming, developer, video, streaming, music,
    email, social, SSO, Wi-Fi, delivery) — NO real brand logos or site clones.
  • A bright red "AUTHORIZED SECURITY AWARENESS SIMULATION" banner and a
    "DO NOT ENTER REAL PASSWORDS" warning appear on every single page.
  • Demo submissions stream LIVE into your terminal and are saved locally
    to logs/phishing_capture.log (mode 0600). Nothing is ever forwarded.
  • Optional local HTTPS (self-signed, openssl) for teaching certificate
    warnings; no Cloudflare bypass or deceptive URL masking is provided,
    because those techniques exist to disguise real credential theft.
    Use option 5 instead to inspect suspicious links defensively.

EOF
    pause
}

phish_run() {
    section "Launch local awareness simulation"
    if ! openpen_auth_gate "Phishing awareness simulation" "127.0.0.1 only"; then pause; return; fi

    printf '\n  %sSelect a generic training scenario:%s\n' "${C_BOLD}" "${C_RESET}"
    local i=1 item key label
    for item in "${PHISH_SCENARIOS[@]}"; do
        key="${item%%:*}"; label="${item#*:}"
        printf '   %s%2d)%s %-14s %s\n' "${C_ACCENT}${C_BOLD}" "$i" "${C_RESET}" "$key" "$label"
        i=$(( i + 1 ))
    done
    prompt_default "Scenario number" "1" idx
    if ! valid_int "$idx" 1 "${#PHISH_SCENARIOS[@]}"; then err "Invalid scenario."; pause; return; fi
    local tpl="${PHISH_SCENARIOS[$(( idx - 1 ))]}"
    tpl="${tpl%%:*}"

    prompt_default "Local port (1024-65535)" "8080" port
    valid_int "$port" 1024 65535 || { err "Invalid port."; pause; return; }
    local use_https=""
    if confirm "Enable local self-signed HTTPS (requires openssl)"; then use_https="--https"; fi

    local log="${OPENPEN_LOG_DIR}/phishing_capture.log"
    openpen_log "PHISHING SIMULATION START" "scenario=${tpl} port=${port} bind=127.0.0.1 https=$([[ -n "$use_https" ]] && echo yes || echo no)"
    printf '\n%s[*] Demo submissions appear LIVE in this terminal. Ctrl-C to stop.%s\n' "${C_CYAN}" "${C_RESET}"
    # shellcheck disable=SC2086
    python3 "${OPENPEN_HOME}/tools/phishing_sim.py" --port "$port" --template "$tpl" \
        --log "$log" $use_https
    openpen_log "PHISHING SIMULATION STOP" "scenario=${tpl} port=${port}"
    pause
}

phish_log() {
    section "Local simulation capture log"
    local log="${OPENPEN_LOG_DIR}/phishing_capture.log"
    if [[ -f "$log" && -s "$log" ]]; then
        python3 - "$log" <<'PY'
import json, sys
rows = [json.loads(l) for l in open(sys.argv[1], encoding="utf-8", errors="replace") if l.strip()]
print("  Total demo submissions: {}\n".format(len(rows)))
for i, r in enumerate(rows, 1):
    print("  #{}  {}  [{}]".format(i, r.get("timestamp", ""), r.get("template", "")))
    print("       username: {} | demo password: {} | from: {}".format(
        r.get("username", ""), r.get("demo_password", ""), r.get("client", "")))
PY
        printf '\n'
        if confirm "Clear the capture log"; then
            : > "$log"; chmod 600 "$log"; ok "Capture log cleared."
        fi
    else
        ok "No simulated submissions recorded yet."
    fi
    pause
}

phish_url_check() {
    section "Inspect a suspicious link (defensive)"
    prompt_default "Paste a URL to analyze" "" u
    [[ -n "$u" ]] || { err "No URL entered."; pause; return; }
    python3 "${OPENPEN_HOME}/tools/url_inspect.py" "$u"
    pause
}

menu_phishing() {
    while true; do
        ui_top "05  PHISHING AWARENESS LAB" "Localhost-only training · live terminal feed"
        ui_row "1)" "Start scenario (10 generic templates)" "127.0.0.1"
        ui_row "2)" "View / clear local captures" "0600"
        ui_row "3)" "Inspect a suspicious URL (masking / typosquat)" "defensive"
        ui_row "4)" "Safety rules & why no URL masking" "info"
        ui_row "0)" "Back to main menu" ""
        ui_tip "No brand clones · no credential forwarding · no external hosting"
        prompt_default "Choose" "0" c
        case "$c" in
            1) phish_run ;;
            2) phish_log ;;
            3) phish_url_check ;;
            4) phish_info ;;
            0) return ;;
            *) err "Invalid choice." ;;
        esac
    done
}
