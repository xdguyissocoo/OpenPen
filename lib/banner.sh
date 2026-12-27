#!/usr/bin/env bash
# OpenPen :: gradient FIGlet-style banner, disclaimer and authorization gate

# Built-in FIGlet "standard"-style art (6 rows, 56 columns).
OPENPEN_ART_BIG='
  ____   _____   ______  _   _   _____   ______  _   _  
 / __ \ |  __ \ |  ____|| \ | | |  __ \ |  ____|| \ | | 
| |  | || |__) || |__   |  \| | | |__) || |__   |  \| | 
| |  | ||  ___/ |  __|  | |\  | |  ___/ |  __|  | |\  | 
| |__| || |     | |____ | | \_| | |     | |____ | | \_| 
 \____/ |_|     |______||_|  \_||_|     |______||_|  \_|'

# Compact 4-row art for narrow phone terminals (28 columns).
OPENPEN_ART_SMALL='
  ___  _  _  ___  ___  _  _ 
 / __|| \| || _ || __|| \| | 
 \__ \| .` || _/| _| | .` | 
 |___/|_|\_||___||___||_|\_|'

_gradient_color() {
    local idx="$1"
    if [[ -z "${NO_COLOR:-}" ]]; then
        if [[ "${_USE256:-0}" -eq 1 ]]; then
            printf '\033[38;5;%sm' "${_P256[$(( idx % ${#_P256[@]} ))]}"
        else
            printf '\033[1;%sm' "${_P16[$(( idx % ${#_P16[@]} ))]}"
        fi
    fi
}

_print_gradient_art() {
    local line i=0
    while IFS= read -r line; do
        [[ -z "$line" ]] && continue
        printf '%s%s%s\n' "$(_gradient_color "$i")" "$line" "${C_RESET}"
        i=$(( i + 1 ))
    done
}

openpen_banner() {
    ui_init
    local bar="$(ui_repeat '═' "$UI_W")"
    local thin="$(ui_repeat '─' "$UI_W")"
    printf '%s╔%s╗%s\n' "${C_PRIMARY}" "$bar" "${C_RESET}"

    if command -v figlet >/dev/null 2>&1 && (( UI_W >= 58 )); then
        figlet -f standard OPENPEN | _print_gradient_art
    elif (( UI_W >= 58 )); then
        printf '%s\n' "${OPENPEN_ART_BIG}" | _print_gradient_art
    else
        printf '%s\n' "${OPENPEN_ART_SMALL}" | _print_gradient_art
    fi

    printf '%s╠%s╣%s\n' "${C_PRIMARY}" "$thin" "${C_RESET}"
    local tagline=' Open-source authorized security toolkit'
    local pad=$(( UI_W - 2 - ${#tagline} - 9 ))
    (( pad < 1 )) && pad=1
    printf '%s║%s%s%s  %s[v%s]%s%s║%s\n' \
        "${C_PRIMARY}" "${C_CYAN}${C_BOLD}" "$tagline" "${C_RESET}" \
        "${C_DIM}" "${OPENPEN_VERSION}" "${C_RESET}" "$(ui_repeat ' ' "$pad")" "${C_PRIMARY}"
    local warn=' ONLY YOUR OWN DEVICE / LAB — OR WITH EXPLICIT PERMISSION'
    local wpad=$(( UI_W - 2 - ${#warn} ))
    (( wpad < 0 )) && wpad=0
    printf '%s║%s%s%s%s║%s\n' \
        "${C_PRIMARY}" "${C_YELLOW}${C_BOLD}" "$warn" "$(ui_repeat ' ' "$wpad")" "${C_RESET}${C_PRIMARY}" ""
    printf '%s╚%s╝%s\n' "${C_PRIMARY}" "$bar" "${C_RESET}"
}

openpen_disclaimer() {
    local bar="$(ui_repeat '═' "$(( UI_W - 2 ))")"
    printf '\n%s╔═ LEGAL & ETHICAL USE NOTICE %s╗%s\n' "${C_RED}${C_BOLD}" \
        "$(ui_repeat '═' "$(( UI_W - 31 ))")" "${C_RESET}"
    cat <<'EOF'

  USE WITH YOUR OWN DEVICE ONLY — OR ONLY IF YOU HAVE EXPLICIT
  PERMISSION FROM THE OWNER OF EVERY SYSTEM AND NETWORK YOU TEST.

  Unauthorized scanning, handshake capture, deauthentication, password
  testing, load testing, or social-engineering simulation may violate
  local laws (e.g. CFAA, Computer Misuse Act, IT Act) and ISP policies.

  By continuing you accept full responsibility for your actions.
  OpenPen is provided "as is" for lawful education, CTFs, lab environments
  and authorized security assessments only, with no liability for misuse.

EOF
    printf '%s╚%s╝%s\n' "${C_RED}${C_BOLD}" "$bar" "${C_RESET}"
}

# Confirm authorization before any active/offensive module.
openpen_auth_gate() {
    local module="$1"
    local target="${2:-not specified}"
    local w=$(( UI_W - 4 ))
    (( w < 20 )) && w=20
    local border="${C_YELLOW}│${C_RESET}"
    printf '\n%s┌─ AUTHORIZATION REQUIRED %s┐%s\n' "${C_YELLOW}${C_BOLD}" \
        "$(ui_repeat '─' "$(( UI_W - 27 > 1 ? UI_W - 27 : 1 ))")" "${C_RESET}"
    printf '%s %-*s %s\n' "$border" "$w" "Module: ${module}" "$border"
    printf '%s %-*s %s\n' "$border" "$w" "Target : ${target}" "$border"
    printf '%s %-*s %s\n' "$border" "$w" "Only hardware/networks you own or hold written permission for." "$border"
    printf '%s%s┘%s\n' "${C_YELLOW}" "$(ui_repeat '─' "$(( UI_W - 2 ))")" "${C_RESET}"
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
