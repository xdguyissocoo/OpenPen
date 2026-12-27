#!/usr/bin/env bash
# OpenPen :: localhost-only security awareness phishing simulation

phish_info() {
    section "Phishing awareness simulation — guardrails"
    cat <<'EOF'
  This module hosts a clearly labelled TRAINING page to test and teach
  phishing awareness on your own device / authorized training network.

  • Binds to 127.0.0.1 ONLY — never exposed to the network or internet.
  • Every page displays a visible "AUTHORIZED SECURITY AWARENESS SIMULATION"
    banner and explicitly warns not to enter real passwords.
  • No real brand impersonation, no email sending, no credential forwarding.
  • Demo submissions are written locally to logs/phishing_capture.log (chmod 600)
    so you can review who submitted during an authorized awareness exercise.
  • Stop the server with Ctrl-C.

EOF
    pause
}

phish_run() {
    section "Launch localhost training simulation"
    if ! openpen_auth_gate "Phishing awareness simulation" "127.0.0.1 only"; then pause; return; fi
    prompt_default "Template (login / wifi / delivery)" "login" tpl
    case "$tpl" in login|wifi|delivery) ;; *) err "Unknown template."; pause; return ;; esac
    prompt_default "Local port (1024-65535)" "8080" port
    valid_int "$port" 1024 65535 || { err "Invalid port."; pause; return; }
    local log="${OPENPEN_LOG_DIR}/phishing_capture.log"
    printf '%s[*] Starting simulation on http://127.0.0.1:%s  (Ctrl-C to stop)%s\n' \
        "${C_CYAN}" "$port" "${C_RESET}"
    openpen_log "PHISHING SIMULATION START" "template=${tpl} port=${port} bind=127.0.0.1"
    python3 "${OPENPEN_HOME}/tools/phishing_sim.py" --port "$port" --template "$tpl" --log "$log"
    openpen_log "PHISHING SIMULATION STOP" "template=${tpl} port=${port}"
    pause
}

phish_log() {
    section "Local simulation capture log"
    local log="${OPENPEN_LOG_DIR}/phishing_capture.log"
    if [[ -f "$log" && -s "$log" ]]; then
        cat "$log"
    else
        ok "No simulated submissions recorded yet."
    fi
    pause
}

menu_phishing() {
    while true; do
        section "05  PHISHING AWARENESS SIMULATION"
        printf '  %s1)%s Start localhost training page\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s2)%s View local simulation captures\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s3)%s Safety rules & what this module does NOT do\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s0)%s Back to main menu\n' "${C_YELLOW}" "${C_RESET}"
        prompt_default "Choose" "0" c
        case "$c" in
            1) phish_run ;;
            2) phish_log ;;
            3) phish_info ;;
            0) return ;;
            *) err "Invalid choice." ;;
        esac
    done
}
