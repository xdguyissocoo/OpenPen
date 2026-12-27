#!/usr/bin/env bash
# OpenPen :: theme & terminal UI helpers

OPENPEN_THEME="${OPENPEN_THEME:-cyber}"
UI_W="${UI_W:-72}"
_P256=(51 45 39 33 27 21); _P16=(36 36 34 34 34 34)
C_PRIMARY=''; C_ACCENT=''; C_TAG=''
[[ -n "${NO_COLOR:-}" ]] || C_PRIMARY=$'\033[1;36m'

# Compute a comfortable content width for narrow Termux screens and wide PCs.
_ui_cols() {
    local c="${COLUMNS:-0}"
    if [[ "$c" == "0" || -z "$c" ]] && command -v tput >/dev/null 2>&1; then
        c="$(tput cols 2>/dev/null || echo 68)"
    fi
    [[ "$c" =~ ^[0-9]+$ ]] || c=68
    if (( c < 40 )); then c=40; fi
    if (( c > 72 )); then c=72; fi
    UI_W=$c
}

_ui_gradient() {
    # Palette entries: 256-color code or basic ANSI color code.
    case "$OPENPEN_THEME" in
        matrix)
            _P256=(46 40 34 28 22 28); _P16=(32 32 32 32 32 32)
            C_PRIMARY=$'\033[1;32m'; C_ACCENT=$'\033[1;36m'; C_TAG=$'\033[38;5;46m'
            ;;
        crimson)
            _P256=(196 202 208 214 220 226); _P16=(31 31 33 33 33 33)
            C_PRIMARY=$'\033[1;31m'; C_ACCENT=$'\033[1;33m'; C_TAG=$'\033[38;5;208m'
            ;;
        *)  # cyber (default)
            _P256=(51 45 39 33 27 21); _P16=(36 36 34 34 34 34)
            C_PRIMARY=$'\033[1;36m'; C_ACCENT=$'\033[1;35m'; C_TAG=$'\033[38;5;51m'
            ;;
    esac
    if [[ -n "${NO_COLOR:-}" ]]; then
        C_PRIMARY=''; C_ACCENT=''; C_TAG=''
    fi
}

ui_init() {
    _ui_cols
    _ui_gradient
    if [[ "${TERM:-}" == *256color* || -n "${COLORTERM:-}" ]] && [[ -z "${NO_COLOR:-}" ]]; then
        _USE256=1
    else
        _USE256=0
    fi
}

ui_repeat() {
    local ch="$1" n="$2" out=''
    while (( ${#out} < n )); do out+="$ch"; done
    printf '%s' "${out:0:$n}"
}

ui_bar() { printf '%s\n' "${C_DIM}$(ui_repeat '─' "$UI_W")${C_RESET}"; }

ui_top() {
    local title="$1"
    local sub="${2:-}"
    local pad=$(( UI_W - 4 - ${#title} ))
    (( pad < 0 )) && pad=0
    printf '%s╭── %s%s %s╮%s\n' "${C_PRIMARY}" "${C_BOLD}" "$title" "$(ui_repeat '─' "$pad")" "${C_RESET}"
    if [[ -n "$sub" ]]; then
        local spad=$(( UI_W - 4 - ${#sub} ))
        (( spad < 0 )) && spad=0
        printf '%s│ %s%s%s │%s\n' "${C_PRIMARY}" "${C_DIM}" "$sub" "$(ui_repeat ' ' "$spad")" "${C_RESET}"
    fi
    printf '%s╰%s╯%s\n' "${C_PRIMARY}" "$(ui_repeat '─' "$(( UI_W - 2 ))")" "${C_RESET}"
}

ui_row() {
    local num="$1" label="$2" badge="${3:-}"
    local badge_str=''
    [[ -n "$badge" ]] && badge_str=" [${badge}]"
    local pad=$(( UI_W - 4 - ${#num} - ${#label} - ${#badge_str} ))
    (( pad < 1 )) && pad=1
    printf '  %s%s%s  %-*s%s%s%s\n' "${C_ACCENT}${C_BOLD}" "$num" "${C_RESET}" \
        "$(( ${#label} + pad ))" "$label" "${C_DIM}" "$badge_str" "${C_RESET}"
}

ui_status_badge() {
    if have_cmd "$1"; then printf '%s✓%s' "${C_GREEN}" "${C_RESET}"
    else printf '%s·%s' "${C_DIM}" "${C_RESET}"; fi
}

ui_tip() { printf '%s  ╵ %s%s\n' "${C_DIM}" "$*" "${C_RESET}"; }
