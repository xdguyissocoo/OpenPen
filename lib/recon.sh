#!/usr/bin/env bash
# OpenPen :: authorized network reconnaissance & vulnerability scan

recon_netinfo() {
    section "Local network information"
    if have_cmd ip; then ip -br addr show; else ifconfig -a 2>/dev/null || true; fi
    printf '\n'
    if have_cmd ip; then printf 'Routes:\n'; ip route show; fi
    printf '\nDNS (resolv.conf):\n'; cat /etc/resolv.conf 2>/dev/null || true
    if have_cmd arp; then printf '\nARP cache:\n'; arp -a 2>/dev/null || true; fi
    pause
}

recon_hosts() {
    section "Host discovery (own network)"
    if ! openpen_auth_gate "Host discovery" "local subnet"; then pause; return; fi
    prompt_default "Subnet / target (e.g. 192.168.1.0/24)" "127.0.0.1" subnet
    check_target_authorization "$subnet" || { pause; return; }
    if have_cmd nmap; then
        nmap -sn "$subnet"
    else
        warn "nmap not installed; using limited ping check (install via module 8 for full sweep)."
        python3 - "${subnet%.*}.1-20" <<'PY' 2>/dev/null || true
import socket, subprocess, sys
rng = sys.argv[1].rsplit(".", 1)
prefix, span = rng[0], rng[1]
lo, hi = (map(int, span.split("-")) if "-" in span else (int(span), int(span)))
for i in range(lo, min(hi, 254) + 1):
    ip = "{}.{}".format(prefix, i)
    r = subprocess.run(["ping", "-c", "1", "-W", "1", ip],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if r.returncode == 0:
        try:
            name = socket.gethostbyaddr(ip)[0]
        except OSError:
            name = ""
        print("[up] {} {}".format(ip, name))
PY
    fi
    openpen_log "HOST DISCOVERY" "target=${subnet}"
    pause
}

recon_ports() {
    section "Port / service scan (authorized target)"
    if ! openpen_auth_gate "Port scan" "specified host"; then pause; return; fi
    prompt_default "Target host" "127.0.0.1" host
    check_target_authorization "$host" || { pause; return; }
    if have_cmd nmap; then
        prompt_default "Nmap arguments" "-sV --top-ports 100 -T3" nargs
        # shellcheck disable=SC2086
        nmap $nargs "$host"
    else
        warn "nmap not installed; using Python TCP connect scan (ports 1-1024)."
        python3 - "$host" <<'PY'
import socket, sys
host = sys.argv[1]
for port in range(1, 1025):
    try:
        with socket.create_connection((host, port), timeout=0.25):
            try:
                svc = socket.getservbyport(port)
            except OSError:
                svc = "unknown"
            print("[open] {:<5} {}".format(port, svc))
    except OSError:
        pass
print("[*] Scan complete.")
PY
    fi
    openpen_log "PORT SCAN" "host=${host}"
    pause
}

recon_vuln() {
    section "Safe vulnerability script scan (nmap)"
    require_cmd nmap || { pause; return; }
    if ! openpen_auth_gate "Vulnerability script scan" "specified host"; then pause; return; fi
    prompt_default "Target host" "127.0.0.1" host
    check_target_authorization "$host" || { pause; return; }
    nmap -sV --script safe "$host"
    openpen_log "VULN SCRIPT SCAN" "host=${host}"
    pause
}

recon_dns() {
    section "DNS / WHOIS recon"
    prompt_default "Domain or IP" "example.com" target
    if have_cmd dig || have_cmd nslookup || have_cmd whois; then
        for rec in A AAAA MX NS TXT; do
            if have_cmd dig; then
                printf '\n--- %s ---\n' "$rec"
                dig +short "$rec" "$target" 2>/dev/null || true
            elif have_cmd nslookup; then
                printf '\n--- %s ---\n' "$rec"
                nslookup -type="$rec" "$target" 2>/dev/null || true
            fi
        done
        if have_cmd whois; then printf '\n--- WHOIS ---\n'; whois "$target" 2>/dev/null | head -40; fi
    else
        python3 - "$target" <<'PY'
import socket, sys
t = sys.argv[1]
try:
    print("Addresses:", ", ".join({i[4][0] for i in socket.getaddrinfo(t, None)}))
except OSError as e:
    print("Lookup failed:", e)
PY
        hint "Install dnsutils / whois for full DNS & WHOIS records (module 8)."
    fi
    pause
}

menu_recon() {
    while true; do
        section "06  NETWORK RECON & VULNERABILITY SCAN"
        printf '  %s1)%s Show local network / routing / ARP info\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s2)%s Host discovery (own subnet)\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s3)%s Port & service scan\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s4)%s Safe vulnerability script scan (nmap --script safe)\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s5)%s DNS / WHOIS lookup\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s0)%s Back to main menu\n' "${C_YELLOW}" "${C_RESET}"
        prompt_default "Choose" "0" c
        case "$c" in
            1) recon_netinfo ;;
            2) recon_hosts ;;
            3) recon_ports ;;
            4) recon_vuln ;;
            5) recon_dns ;;
            0) return ;;
            *) err "Invalid choice." ;;
        esac
    done
}
