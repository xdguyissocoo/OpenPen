#!/usr/bin/env bash
# OpenPen :: hash identification & recovery (authorized hashes only)

hash_identify() {
    section "Hash identification"
    prompt_default "Paste a hash" "" h
    [[ -n "$h" ]] || { err "No hash entered."; pause; return; }
    python3 "${OPENPEN_HOME}/tools/hash_crack.py" --hash "$h" --identify-only
    pause
}

hash_generate() {
    section "Generate hashes"
    printf '  %s1)%s Hash a text string\n' "${C_GREEN}" "${C_RESET}"
    printf '  %s2)%s Hash a file\n' "${C_GREEN}" "${C_RESET}"
    prompt_default "Choose" "1" c
    if [[ "$c" == "2" ]]; then
        prompt_default "File path" "" f
        [[ -f "$f" ]] || { err "File not found."; pause; return; }
        if have_cmd sha256sum; then
            printf 'MD5    : %s\n' "$(md5sum "$f" 2>/dev/null | cut -d' ' -f1)"
            printf 'SHA1   : %s\n' "$(sha1sum "$f" 2>/dev/null | cut -d' ' -f1)"
            printf 'SHA256 : %s\n' "$(sha256sum "$f" 2>/dev/null | cut -d' ' -f1)"
            printf 'SHA512 : %s\n' "$(sha512sum "$f" 2>/dev/null | cut -d' ' -f1)"
        else
            python3 - "$f" <<'PY'
import hashlib, sys
data = open(sys.argv[1], "rb").read()
for name in ("md5", "sha1", "sha256", "sha512"):
    print("{:7s}: {}".format(name.upper() + " ", getattr(hashlib, name)(data).hexdigest()))
PY
        fi
    else
        prompt_default "Text to hash" "" text
        python3 - "$text" <<'PY'
import hashlib, sys
data = sys.argv[1].encode("utf-8")
for name in ("md5", "sha1", "sha224", "sha256", "sha384", "sha512"):
    print("{:8s}: {}".format(name.upper(), getattr(hashlib, name)(data).hexdigest()))
PY
    fi
    pause
}

hash_crack_run() {
    section "Hash recovery (wordlist attack)"
    if ! openpen_auth_gate "Hash cracking" "user-supplied hash file"; then pause; return; fi
    local h=""
    prompt_default "Paste the hash (or press Enter to load a file)" "" h
    local hfile="${OPENPEN_HOME}/logs/hash-target.txt"
    if [[ -n "$h" ]]; then
        printf '%s\n' "$h" > "$hfile"
    else
        prompt_default "Path to hash file" "" hfile
        [[ -f "$hfile" ]] || { err "Hash file not found."; pause; return; }
    fi
    prompt_default "Wordlist path" "${OPENPEN_HOME}/wordlists/common.txt" wl
    [[ -f "$wl" ]] || { err "Wordlist not found: $wl"; hint "Generate one in module 7."; pause; return; }

    # Choose backend: hashcat > john > python fallback
    if have_cmd hashcat; then
        local hval m=0
        hval="$(head -n1 "$hfile" | tr -d '\r\n')"
        case "${#hval}" in
            32) m=0 ;;       # MD5 (also NTLM with -m 1000)
            40) m=100 ;;     # SHA1
            56) m=1300 ;;    # SHA224
            64) m=1400 ;;    # SHA256
            96) m=10800 ;;   # SHA384
            128) m=1700 ;;   # SHA512
            *) m=0 ;;
        esac
        if [[ "$hval" == '$2a'* || "$hval" == '$2b'* || "$hval" == '$2y'* ]]; then m=3200
        elif [[ "$hval" == '$6$'* ]]; then m=1800
        elif [[ "$hval" == '$1$'* ]]; then m=500; fi
        printf '%s[*] Using hashcat (mode -m %s). Tip: use -m 1000 for NTLM. CPU fallback unless OpenCL GPU present.%s\n' \
            "${C_CYAN}" "$m" "${C_RESET}"
        hashcat -m "$m" -a 0 --force "$hfile" "$wl"
    elif have_cmd john; then
        printf '%s[*] Using John the Ripper.%s\n' "${C_CYAN}" "${C_RESET}"
        john --wordlist="$wl" "$hfile"
        john --show "$hfile" || true
    else
        printf '%s[*] Using built-in Python cracker (MD5, SHA-1/2, NTLM + common mutations).%s\n' "${C_CYAN}" "${C_RESET}"
        python3 "${OPENPEN_HOME}/tools/hash_crack.py" --hash-file "$hfile" --wordlist "$wl"
        hint "For GPU/bcrypt/crypt hashes, install hashcat or john from module 8."
    fi
    openpen_log "HASH CRACK ATTEMPT" "wordlist=${wl} backend=$(have_cmd hashcat && echo hashcat || (have_cmd john && echo john || echo python))"
    pause
}

hash_verify() {
    section "Verify password against a hash"
    prompt_default "Hash" "" h
    prompt_default "Candidate password" "" pw
    python3 "${OPENPEN_HOME}/tools/hash_crack.py" --hash "$h" --check "$pw"
    pause
}

menu_hashes() {
    while true; do
        section "02  HASH IDENTIFICATION & CRACKING"
        printf '  %s1)%s Identify hash type\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s2)%s Crack hash with wordlist (hashcat / john / Python)\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s3)%s Generate hashes (string or file)\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s4)%s Verify a candidate password\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s0)%s Back to main menu\n' "${C_YELLOW}" "${C_RESET}"
        prompt_default "Choose" "0" c
        case "$c" in
            1) hash_identify ;;
            2) hash_crack_run ;;
            3) hash_generate ;;
            4) hash_verify ;;
            0) return ;;
            *) err "Invalid choice." ;;
        esac
    done
}
