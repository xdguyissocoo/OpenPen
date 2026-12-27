#!/usr/bin/env bash
# OpenPen :: dependency checker & optional tool installer

CORE_TOOLS=(bash python3 git curl)
OPTIONAL_TOOLS=(figlet nmap aircrack-ng airodump-ng hashcat john hydra wrk ab dig whois)

deps_status() {
    section "Dependency status"
    printf '  %sCORE:%s\n' "${C_CYAN}${C_BOLD}" "${C_RESET}"
    for c in "${CORE_TOOLS[@]}"; do
        if have_cmd "$c"; then printf '    %s[ok]%s %s\n' "${C_GREEN}" "${C_RESET}" "$c"
        else printf '    %s[MISSING]%s %s\n' "${C_RED}" "${C_RESET}" "$c"; fi
    done
    printf '\n  %sOPTIONAL (offensive / assessment tools):%s\n' "${C_CYAN}${C_BOLD}" "${C_RESET}"
    for c in "${OPTIONAL_TOOLS[@]}"; do
        if have_cmd "$c"; then printf '    %s[ok]%s %s\n' "${C_GREEN}" "${C_RESET}" "$c"
        else printf '    %s[--]%s %s\n' "${C_DIM}" "${C_RESET}" "$c"; fi
    done
    printf '\n'
    if is_termux; then
        hint "Termux: core is installed with 'pkg install -y git python3 figlet curl'."
        hint "Some network tools live in the root repo: pkg install root-repo"
        hint "Then: pkg install -y nmap aircrack-ng hydra john dnsutils whois apache2-utils"
        hint "Not every package (e.g. hashcat/wrk) is available on Android; OpenPen"
        hint "automatically falls back to its built-in Python modules when missing."
    elif have_cmd apt-get; then
        hint "Debian/Ubuntu: sudo apt install -y nmap aircrack-ng hashcat john hydra apache2-utils dnsutils whois"
    fi
    pause
}

deps_install_core() {
    section "Install core dependencies"
    if is_termux && have_cmd pkg; then
        pkg update -y && pkg install -y git python3 curl figlet
    elif have_cmd apt-get; then
        sudo apt-get update && sudo apt-get install -y git python3 curl figlet
    else
        err "Unsupported package manager; install git, python3, curl and figlet manually."
    fi
    pause
}

deps_install_optional() {
    section "Install optional toolset"
    if ! openpen_auth_gate "Package installation" "device package manager"; then pause; return; fi
    if is_termux && have_cmd pkg; then
        warn "Enabling Termux root-repo (for aircrack-ng / nmap)..."
        pkg install -y root-repo || warn "root-repo enable failed; continuing with available repos."
        local pkgs=(nmap aircrack-ng hydra john dnsutils whois apache2-utils)
        local p
        for p in "${pkgs[@]}"; do
            printf '\n%s[*] Installing %s ...%s\n' "${C_CYAN}" "$p" "${C_RESET}"
            pkg install -y "$p" || warn "Could not install ${p} (may be unavailable on this device)."
        done
        hint "Optional: 'pkg install -y hashcat wrk' if your Termux repo provides them."
    elif have_cmd apt-get; then
        sudo apt-get update
        local pkgs=(nmap aircrack-ng hashcat john hydra apache2-utils dnsutils whois wrk)
        local p
        for p in "${pkgs[@]}"; do
            printf '\n%s[*] Installing %s ...%s\n' "${C_CYAN}" "$p" "${C_RESET}"
            sudo apt-get install -y "$p" || warn "Could not install ${p}."
        done
    else
        err "No supported package manager found."
    fi
    ok "Optional dependency pass complete. Missing tools have built-in fallbacks."
    pause
}

menu_deps() {
    while true; do
        section "08  DEPENDENCIES & TOOL INSTALLER"
        printf '  %s1)%s Show installed / missing tools\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s2)%s Install core packages (git, python3, curl, figlet)\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s3)%s Install optional security tools\n' "${C_GREEN}" "${C_RESET}"
        printf '  %s0)%s Back to main menu\n' "${C_YELLOW}" "${C_RESET}"
        prompt_default "Choose" "0" c
        case "$c" in
            1) deps_status ;;
            2) deps_install_core ;;
            3) deps_install_optional ;;
            0) return ;;
            *) err "Invalid choice." ;;
        esac
    done
}
