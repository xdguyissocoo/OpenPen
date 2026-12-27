#!/usr/bin/env bash
# OpenPen :: Wi-Fi audit & handshake recovery (own network / explicit permission only)

wifi_status() {
    section "Wi-Fi audit capability check"
    if is_root; then ok "Root / elevated shell: yes"; else warn "Root / elevated shell: no (monitor mode usually needs root)"; fi
    for c in iw ip airodump-ng aireplay-ng airmon-ng aircrack-ng wifite; do
        if have_cmd "$c"; then ok "${c}: available"; else warn "${c}: not installed"; fi
    done
    printf '\n'
    if is_termux; then
        warn "Termux / Android notes:"
        hint "Monitor mode + packet injection requires a rooted device with a"
        hint "nexmon-capable firmware or an external USB Wi-Fi adapter (OTG)."
        hint "Install the tools: pkg install root-repo && pkg install aircrack-ng"
        hint "Internal Android Wi-Fi chipsets usually do NOT support monitor/injection."
    else
        hint "Linux: sudo apt install aircrack-ng iw wireless-tools"
    fi
    pause
}

wifi_interfaces() {
    section "Wireless interfaces"
    if have_cmd iw; then iw dev 2>&1 || true
    elif have_cmd ip; then ip -br link show 2>&1 || true
    else err "Neither 'iw' nor 'ip' is available."
    fi
    pause
}

wifi_start_monitor() {
    section "Enable monitor mode"
    if ! is_root; then err "Root is required to change wireless mode."; pause; return; fi
    prompt_default "Wireless interface (e.g. wlan0)" "wlan0" iface
    if have_cmd airmon-ng; then
        airmon-ng check kill >/dev/null 2>&1 || true
        airmon-ng start "$iface"
    elif have_cmd iw; then
        ip link set "$iface" down || { err "Could not bring interface down."; pause; return; }
        iw "$iface" set monitor control || { err "Monitor mode unsupported on ${iface}."; ip link set "$iface" up; pause; return; }
        ip link set "$iface" up
        ok "Monitor mode enabled on ${iface} (check 'iw dev' for the mon interface)."
    else
        err "Install aircrack-ng or iw first (module 8)."
    fi
    pause
}

wifi_stop_monitor() {
    section "Restore managed mode"
    if ! is_root; then err "Root is required."; pause; return; fi
    prompt_default "Monitor interface to stop" "wlan0mon" iface
    if have_cmd airmon-ng; then airmon-ng stop "$iface"
    else
        ip link set "$iface" down 2>/dev/null || true
        iw "$iface" set type managed 2>/dev/null || true
        ip link set "$iface" up 2>/dev/null || true
        ok "Restored managed mode on ${iface}."
    fi
    pause
}

wifi_scan() {
    section "Capture nearby networks / handshake (airodump-ng)"
    require_cmd airodump-ng || { pause; return; }
    if ! openpen_auth_gate "Wi-Fi capture / scan" "local wireless airspace"; then pause; return; fi
    prompt_default "Monitor interface" "wlan0mon" mon
    prompt_default "Capture duration (seconds, 5-120)" "20" secs
    if ! valid_int "$secs" 5 120; then err "Invalid duration."; pause; return; fi
    local out="${OPENPEN_HOME}/logs/wifi-scan-$(date +%Y%m%d-%H%M%S)"
    warn "Only capture networks you own or are authorized to assess."
    printf '%s[*] Scanning %s for %ss -> %s-*.csv%s\n' "${C_CYAN}" "$mon" "$secs" "$out" "${C_RESET}"
    timeout "$secs" airodump-ng --write "$out" --write-interval 2 "$mon" || true
    ok "Capture saved: ${out}-01.csv (and .cap)"
    openpen_log "WIFI CAPTURE" "iface=${mon} duration=${secs}s prefix=${out}"
    pause
}

wifi_handshake() {
    section "WPA/WPA2 handshake capture (own AP / lab only)"
    require_cmd airodump-ng || { pause; return; }
    if ! openpen_auth_gate "WPA handshake capture" "specified BSSID"; then pause; return; fi
    prompt_default "Monitor interface" "wlan0mon" mon
    prompt_default "Target BSSID (AP MAC)" "" bssid
    [[ -n "$bssid" ]] || { err "BSSID is required."; pause; return; }
    prompt_default "Channel" "6" ch
    prompt_default "Capture duration (seconds, 10-180)" "60" secs
    if ! valid_int "$secs" 10 180; then err "Invalid duration."; pause; return; fi
    local cap="${OPENPEN_HOME}/logs/handshake-${bssid//:/-}-$(date +%Y%m%d-%H%M%S)"
    printf '%s[*] Listening for handshake on %s ch=%s -> %s.cap%s\n' "${C_CYAN}" "$bssid" "$ch" "$cap" "${C_RESET}"

    if have_cmd aireplay-ng && confirm "Send a deauthentication frame to force a handshake (own AP / lab ONLY)"; then
        warn "Deauthentication disrupts client connectivity. Authorized targets only."
        openpen_log "WIFI DEAUTH AUTHORIZED" "bssid=${bssid}"
        timeout "$secs" airodump-ng -c "$ch" --bssid "$bssid" -w "$cap" "$mon" &
        local ad_pid=$!
        sleep 4
        timeout 10 aireplay-ng --deauth 2 -a "$bssid" "$mon" || true
        wait "$ad_pid" 2>/dev/null || true
    else
        timeout "$secs" airodump-ng -c "$ch" --bssid "$bssid" -w "$cap" "$mon" || true
    fi
    ok "Capture written: ${cap}-01.cap"
    hint "Crack it with option 5 using a wordlist."
    openpen_log "WIFI HANDSHAKE CAPTURE" "bssid=${bssid} cap=${cap}-01.cap"
    pause
}

wifi_crack() {
    section "Crack captured handshake / PMKID"
    require_cmd aircrack-ng || { pause; return; }
    if ! openpen_auth_gate "Wi-Fi key recovery" "captured handshake file"; then pause; return; fi
    prompt_default "Capture file (.cap)" "" cap
    [[ -f "$cap" ]] || { err "Capture file not found: $cap"; pause; return; }
    prompt_default "Target BSSID (optional, press Enter to auto)" "" bssid
    prompt_default "Wordlist path" "${OPENPEN_HOME}/wordlists/common.txt" wl
    [[ -f "$wl" ]] || { err "Wordlist not found: $wl"; hint "Generate one in module 7."; pause; return; }
    local -a args=(-a2 -w "$wl")
    [[ -n "$bssid" ]] && args+=(-b "$bssid")
    aircrack-ng "${args[@]}" "$cap"
    openpen_log "WIFI CRACK ATTEMPT" "cap=${cap} wordlist=${wl}"
    pause
}

menu_wifi() {
    while true; do
        section "01  WI-FI AUDIT / HANDSHAKE RECOVERY"
        printf '  %s1)%s Capability check & Termux notes\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s2)%s List wireless interfaces\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s3)%s Enable monitor mode\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s4)%s Scan / capture nearby networks\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s5)%s Capture WPA handshake (own AP / lab)\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s6)%s Crack captured handshake with wordlist\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s7)%s Restore managed mode\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s0)%s Back to main menu\n' "${C_YELLOW}" "${C_RESET}"
        prompt_default "Choose" "0" c
        case "$c" in
            1) wifi_status ;;
            2) wifi_interfaces ;;
            3) wifi_start_monitor ;;
            4) wifi_scan ;;
            5) wifi_handshake ;;
            6) wifi_crack ;;
            7) wifi_stop_monitor ;;
            0) return ;;
            *) err "Invalid choice." ;;
        esac
    done
}
