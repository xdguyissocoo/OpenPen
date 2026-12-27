#!/usr/bin/env bash
# OpenPen :: authorized service login / password audit

pw_hydra() {
    section "Hydra service login audit (authorized target only)"
    require_cmd hydra || { pause; return; }
    if ! openpen_auth_gate "Service password audit" "target host/service"; then pause; return; fi
    prompt_default "Target host (IP or hostname)" "127.0.0.1" host
    check_target_authorization "$host" || { pause; return; }
    prompt_default "Service (ssh, ftp, http-get, smb, rdp, mysql...)" "ftp" svc
    prompt_default "Single username (blank to use a userlist)" "admin" user
    local -a cmd=(hydra -t 4 -f -W 2)
    if [[ -z "$user" ]]; then
        prompt_default "Usernames file" "${OPENPEN_HOME}/wordlists/users.txt" ulist
        [[ -f "$ulist" ]] || { err "Userlist not found."; pause; return; }
        cmd+=(-L "$ulist")
    else
        cmd+=(-l "$user")
    fi
    prompt_default "Password wordlist" "${OPENPEN_HOME}/wordlists/common.txt" plist
    [[ -f "$plist" ]] || { err "Wordlist not found: $plist"; hint "Generate one in module 7."; pause; return; }
    cmd+=(-P "$plist" "${svc}://${host}")
    printf '\n%sCommand preview: %s%s\n' "${C_DIM}" "${cmd[*]}" "${C_RESET}"
    if confirm "Run this login audit now"; then
        "${cmd[@]}"
        openpen_log "HYDRA AUDIT" "service=${svc} host=${host}"
    fi
    pause
}

pw_builtin() {
    section "Built-in bounded HTTP Basic / FTP audit"
    if ! openpen_auth_gate "Service credential check" "target host/service"; then pause; return; fi
    prompt_default "Service (http-basic / https-basic / ftp)" "http-basic" svc
    prompt_default "Target host" "127.0.0.1" host
    check_target_authorization "$host" || { pause; return; }
    prompt_default "Usernames file" "${OPENPEN_HOME}/wordlists/users.txt" ulist
    [[ -f "$ulist" ]] || { err "Userlist not found: $ulist"; pause; return; }
    prompt_default "Password wordlist" "${OPENPEN_HOME}/wordlists/common.txt" plist
    [[ -f "$plist" ]] || { err "Wordlist not found: $plist"; pause; return; }
    python3 "${OPENPEN_HOME}/tools/service_check.py" --service "$svc" --host "$host" \
        --users "$ulist" --passwords "$plist" --delay 0.2 --timeout 3
    openpen_log "SERVICE CHECK" "service=${svc} host=${host}"
    pause
}

menu_passwords() {
    while true; do
        section "03  PASSWORD / SERVICE LOGIN AUDIT"
        printf '  %s1)%s Hydra single-service wordlist audit (if installed)\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s2)%s Built-in bounded HTTP Basic / FTP check (no deps)\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s3)%s Generate a wordlist (module 7)\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s0)%s Back to main menu\n' "${C_YELLOW}" "${C_RESET}"
        prompt_default "Choose" "0" c
        case "$c" in
            1) pw_hydra ;;
            2) pw_builtin ;;
            3) utils_wordlist ;;
            0) return ;;
            *) err "Invalid choice." ;;
        esac
    done
}
