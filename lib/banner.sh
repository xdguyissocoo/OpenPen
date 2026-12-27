#!/usr/bin/env bash
# OpenPen :: FIGlet-style banner, disclaimer and authorization gate

# FIGlet "standard"-style art for OPENPEN (used when figlet is unavailable
# or the terminal is too narrow for a centred figlet render).
OPENPEN_ART_BIG='
  ____   _____   ______  _   _   _____   ______  _   _  
 / __ \ |  __ \ |  ____|| \ | | |  __ \ |  ____|| \ | | 
| |  | || |__) || |__   |  \| | | |__) || |__   |  \| | 
| |  | ||  ___/ |  __|  | |\  | |  ___/ |  __|  | |\  | 
| |__| || |     | |____ | | \_| | |     | |____ | | \_| 
 \____/ |_|     |______||_|  \_||_|     |______||_|  \_|'

OPENPEN_ART_SMALL='
  ___  _  _  ___  ___  _  _ 
 / __|| \| || _ || __|| \| |
 \__ \| .` || _/| _| | .` | 
 |___/|_|\_||___||___||_|\_|'

openpen_banner() {
    local cols="${COLUMNS:-0}"
    if [[ "$cols" == "0" || -z "$cols" ]] && command -v tput >/dev/null 2>&1; then
        cols="$(tput cols 2>/dev/null || echo 80)"
    fi
    [[ "$cols" =~ ^[0-9]+$ ]] || cols=80

    if command -v figlet >/dev/null 2>&1 && (( cols >= 60 )); then
        printf '%s\n' "${C_RED}${C_BOLD}$(figlet -f standard OPENPEN)${C_RESET}"
    elif (( cols >= 58 )); then
        printf '%s\n' "${C_RED}${C_BOLD}${OPENPEN_ART_BIG}${C_RESET}"
    else
        printf '%s\n' "${C_RED}${C_BOLD}${OPENPEN_ART_SMALL}${C_RESET}"
    fi

    printf '%s\n' "${C_DIM}  ─────────────────────────────────────────────────────────────${C_RESET}"
    printf '  %sOpen-source authorized penetration testing toolkit%s  %s[v%s]%s\n' \
        "${C_CYAN}${C_BOLD}" "${C_RESET}" "${C_DIM}" "${OPENPEN_VERSION}" "${C_RESET}"
    printf '  %s%s%s\n' "${C_YELLOW}" "FOR YOUR OWN DEVICE / LAB ONLY — OR WITH EXPLICIT WRITTEN PERMISSION" "${C_RESET}"
    printf '%s\n' "${C_DIM}  ─────────────────────────────────────────────────────────────${C_RESET}"
}

openpen_disclaimer() {
    printf '\n%s\n' "${C_RED}${C_BOLD}╔══════════════════════════════════════════════════════════════════╗${C_RESET}"
    printf '%s\n' "${C_RED}${C_BOLD}║                    LEGAL & ETHICAL USE NOTICE                    ║${C_RESET}"
    printf '%s\n' "${C_RED}${C_BOLD}╚══════════════════════════════════════════════════════════════════╝${C_RESET}"
    cat <<'EOF'

  USE WITH YOUR OWN DEVICE ONLY — OR ONLY IF YOU HAVE EXPLICIT
  PERMISSION FROM THE OWNER OF EVERY SYSTEM AND NETWORK YOU TEST.

  Unauthorized scanning, handshake capture, deauthentication, password
  testing, load testing, or social-engineering simulation may violate
  local laws (e.g. CFAA, Computer Misuse Act, IT Act) and ISP policies.

  By continuing you accept full responsibility for your actions.
  The authors of OpenPen provide this software "as is", for lawful
  education, CTFs, lab environments and authorized security assessments
  only, and accept no liability for misuse.

EOF
}

# Confirm authorization before any active/offensive module.
# Usage: openpen_auth_gate "Module name" "Target (if known)"
# Sets OPENPEN_AUTH_OK=1 for this invocation.
openpen_auth_gate() {
    local module="$1"
    local target="${2:-not specified}"
    printf '\n%s[!] AUTHORIZATION REQUIRED — %s%s\n' "${C_YELLOW}${C_BOLD}" "${module}" "${C_RESET}"
    printf '    Target: %s\n' "${target}"
    printf '    %sOnly proceed on hardware/networks you own or have written permission to test.%s\n' \
        "${C_RED}" "${C_RESET}"
    printf '    Type %sI HAVE PERMISSION%s to continue (anything else aborts): ' \
        "${C_GREEN}${C_BOLD}" "${C_RESET}"
    local answer=""
    read -r answer || answer=""
    if [[ "$answer" == "I HAVE PERMISSION" ]]; then
        OPENPEN_AUTH_OK=1
        openpen_log "AUTHORIZATION GRANTED" "${module} | target=${target}"
        printf '    %s[+] Authorization recorded in session log.%s\n' "${C_GREEN}" "${C_RESET}"
        return 0
    fi
    OPENPEN_AUTH_OK=0
    openpen_log "AUTHORIZATION DENIED" "${module} | target=${target}"
    printf '    %s[-] Aborted. No action taken.%s\n' "${C_RED}" "${C_RESET}"
    return 1
}
