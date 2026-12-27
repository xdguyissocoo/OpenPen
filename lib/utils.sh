#!/usr/bin/env bash
# OpenPen :: wordlist, encoding and session utilities

utils_wordlist() {
    section "Wordlist generator"
    prompt_default "Base words (comma-separated)" "admin,root,password,test" words
    prompt_default "Min appended digits" "0" mind
    prompt_default "Max appended digits" "3" maxd
    valid_int "$mind" 0 6 && valid_int "$maxd" 0 6 || { err "Digit length must be 0-6."; pause; return; }
    (( maxd >= mind )) || { err "Max digits must be >= min digits."; pause; return; }
    prompt_default "Output file" "${OPENPEN_HOME}/wordlists/custom.txt" out
    mkdir -p "$(dirname "$out")" 2>/dev/null || true
    python3 "${OPENPEN_HOME}/tools/wordlist.py" -w "$words" -o "$out" \
        --min-digits "$mind" --max-digits "$maxd" --cap 100000
    openpen_log "WORDLIST GENERATED" "output=${out}"
    pause
}

utils_encode() {
    section "Encode / decode utilities"
    printf '  %s1)%s Base64 encode\n' "${C_GREEN}" "${C_RESET}"
    printf '  %s2)%s Base64 decode\n' "${C_GREEN}" "${C_RESET}"
    printf '  %s3)%s URL encode\n' "${C_GREEN}" "${C_RESET}"
    printf '  %s4)%s URL decode\n' "${C_GREEN}" "${C_RESET}"
    printf '  %s5)%s Quick MD5 / SHA256 of text\n' "${C_GREEN}" "${C_RESET}"
    prompt_default "Choose" "1" c
    prompt_default "Input text" "" text
    case "$c" in
        1) printf '%s' "$text" | base64 | tr -d '\n'; printf '\n' ;;
        2) printf '%s' "$text" | base64 -d 2>/dev/null; printf '\n' ;;
        3) python3 -c 'import sys,urllib.parse;print(urllib.parse.quote(sys.argv[1]))' "$text" ;;
        4) python3 -c 'import sys,urllib.parse;print(urllib.parse.unquote(sys.argv[1]))' "$text" ;;
        5) python3 -c 'import sys,hashlib;d=sys.argv[1].encode();print("MD5   :",hashlib.md5(d).hexdigest());print("SHA256:",hashlib.sha256(d).hexdigest())' "$text" ;;
        *) err "Invalid choice." ;;
    esac
    pause
}

utils_mac() {
    section "Random locally-administered MAC generator"
    printf '  For authorized lab / device testing only.\n'
    python3 -c 'import random;print(":".join("%02x" % b for b in [random.randint(0,255) | 2, random.randint(0,255), random.randint(0,255), random.randint(0,255), random.randint(0,255), random.randint(0,255)]))'
    pause
}

utils_logs() {
    section "Session log"
    if [[ -f "$OPENPEN_LOG_FILE" ]]; then
        tail -n 30 "$OPENPEN_LOG_FILE"
        printf '\n'
        if confirm "Clear the session log"; then
            : > "$OPENPEN_LOG_FILE"
            ok "Session log cleared."
        fi
    else
        ok "No session log yet."
    fi
    pause
}

utils_urlcheck() {
    section "URL masking / typosquat inspector"
    prompt_default "Paste a suspicious URL" "" u
    [[ -n "$u" ]] || { err "No URL entered."; pause; return; }
    python3 "${OPENPEN_HOME}/tools/url_inspect.py" "$u"
    pause
}

menu_utils() {
    while true; do
        ui_top "07  WORDLIST & UTILITIES" "Generators, encoders and defensive checks"
        ui_row "1)" "Generate custom wordlist" "python"
        ui_row "2)" "Base64 / URL / hash encoder" "python"
        ui_row "3)" "URL masking / typosquat inspector" "defensive"
        ui_row "4)" "Random local MAC address" "lab"
        ui_row "5)" "View / clear session log" "logs"
        ui_row "0)" "Back to main menu" ""
        prompt_default "Choose" "0" c
        case "$c" in
            1) utils_wordlist ;;
            2) utils_encode ;;
            3) utils_urlcheck ;;
            4) utils_mac ;;
            5) utils_logs ;;
            0) return ;;
            *) err "Invalid choice." ;;
        esac
    done
}
