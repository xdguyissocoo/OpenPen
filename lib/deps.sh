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
    else
        case "$(pkg_manager)" in
            apt)    hint "Debian/Ubuntu: sudo apt install -y nmap aircrack-ng hashcat john hydra apache2-utils dnsutils whois" ;;
            dnf)    hint "Fedora: sudo dnf install -y nmap aircrack-ng hashcat john hydra httpd-tools bind-utils whois" ;;
            pacman) hint "Arch: sudo pacman -S nmap aircrack-ng hashcat john hydra apache bind dnsutils" ;;
            zypper) hint "openSUSE: sudo zypper install nmap aircrack-ng hashcat john hydra apache2-utils bind-utils whois" ;;
        esac
    fi
    pause
}

deps_install_core() {
    section "Install core dependencies"
    local pm; pm="$(pkg_manager)"
    local su=""; [[ "$(id -u)" -ne 0 && "$pm" != "pkg" ]] && su="sudo"
    case "$pm" in
        pkg)    pkg update -y && pkg install -y git python3 curl figlet ;;
        apt)    $su apt-get update -y && $su apt-get install -y git python3 curl figlet ;;
        dnf)    $su dnf install -y git python3 curl figlet ;;
        pacman) $su pacman -S --noconfirm git python3 curl figlet ;;
        zypper) $su zypper install -y git python3 curl figlet ;;
        *) err "Unsupported package manager; install git, python3, curl and figlet manually." ;;
    esac
    pause
}

deps_install_optional() {
    section "Install optional toolset"
    if ! openpen_auth_gate "Package installation" "device package manager"; then pause; return; fi
    local pm; pm="$(pkg_manager)"
    local su=""; [[ "$(id -u)" -ne 0 && "$pm" != "pkg" ]] && su="sudo"
    local pkgs=()
    case "$pm" in
        pkg)
            warn "Enabling Termux root-repo (for aircrack-ng / nmap)..."
            pkg install -y root-repo || warn "root-repo enable failed; continuing."
            pkgs=(nmap aircrack-ng hydra john dnsutils whois apache2-utils)
            ;;
        apt)
            $su apt-get update -y
            pkgs=(nmap aircrack-ng hashcat john hydra apache2-utils dnsutils whois wrk)
            ;;
        dnf)
            pkgs=(nmap aircrack-ng hashcat john hydra httpd-tools bind-utils whois wrk)
            ;;
        pacman)
            pkgs=(nmap aircrack-ng hashcat john hydra apache bind dnsutils wrk)
            ;;
        zypper)
            $su zypper refresh
            pkgs=(nmap aircrack-ng hashcat john hydra apache2-utils bind-utils whois wrk)
            ;;
        *) err "No supported package manager found."; pause; return ;;
    esac
    local p
    for p in "${pkgs[@]}"; do
        printf '\n%s[*] Installing %s ...%s\n' "${C_CYAN}" "$p" "${C_RESET}"
        case "$pm" in
            pkg)    pkg install -y "$p" ;;
            apt)    $su apt-get install -y "$p" ;;
            dnf)    $su dnf install -y "$p" ;;
            pacman) $su pacman -S --noconfirm "$p" ;;
            zypper) $su zypper install -y "$p" ;;
        esac || warn "Could not install ${p} (may be unavailable on this system)."
    done
    ok "Optional dependency pass complete. Missing tools have built-in fallbacks."
    pause
}

menu_deps() {
    while true; do
        ui_top "08  DEPENDENCIES & INSTALLER" "Termux · apt · dnf · pacman"
        ui_row "1)" "Show installed / missing tools" "status"
        ui_row "2)" "Install core packages" "git/python3"
        ui_row "3)" "Install optional security tools" "root"
        ui_row "0)" "Back to main menu" ""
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
