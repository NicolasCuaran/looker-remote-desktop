# shellcheck shell=bash
#
# Looker - shared shell helpers. Source from install-server.sh / uninstall-server.sh.
# This file has no shebang because it is meant to be sourced, not executed.
# The directive on line 1 tells the linter to treat the file as bash.

# Colors (no-op if stdout is not a tty)
if [ -t 1 ]; then
    C_RED=$'\033[0;31m'; C_GREEN=$'\033[0;32m'; C_YELLOW=$'\033[1;33m'
    C_CYAN=$'\033[0;36m'; C_DIM=$'\033[2m'; C_NC=$'\033[0m'
else
    C_RED= ; C_GREEN= ; C_YELLOW= ; C_CYAN= ; C_DIM= ; C_NC=
fi

log_step() { printf '\n%s[%s]%s %s\n' "$C_YELLOW" "$1" "$C_NC" "$2"; }
log_ok()   { printf '  %sOK%s %s\n'     "$C_GREEN"  "$C_NC" "$1"; }
log_info() { printf '     %s%s%s\n'     "$C_DIM"    "$1"    "$C_NC"; }
log_warn() { printf '  %s!!%s %s\n'     "$C_YELLOW" "$C_NC" "$1"; }
log_fail() { printf '  %sERROR%s %s\n'  "$C_RED"    "$C_NC" "$1" >&2; }

log_header() {
    printf '\n%s%s%s\n' "$C_CYAN" "============================================================" "$C_NC"
    printf '%s %s%s\n'  "$C_CYAN" "$1"                                                          "$C_NC"
    printf '%s%s%s\n'   "$C_CYAN" "============================================================" "$C_NC"
}

# require_root: re-exec with sudo if not root. Honors $SUDO_ASKPASS for non-interactive.
require_root() {
    if [ "$(id -u)" -ne 0 ]; then
        if [ -n "${SUDO_ASKPASS:-}" ]; then
            exec sudo -A "$0" "$@"
        else
            exec sudo "$0" "$@"
        fi
    fi
}

# is_jetson: returns 0 if running on a Jetson device (Tegra family).
is_jetson() {
    [ -f /proc/device-tree/model ] && grep -qi 'jetson\|tegra' /proc/device-tree/model 2>/dev/null
}

# ensure_pkg <package>: apt-get install if missing. Idempotent.
ensure_pkg() {
    local pkg="$1"
    if dpkg -s "$pkg" >/dev/null 2>&1; then
        log_info "$pkg ya instalado"
    else
        log_info "instalando $pkg ..."
        DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "$pkg" >/dev/null
        log_ok "$pkg instalado"
    fi
}

# install_file <src> <dst> [mode] [owner]: copia src a dst si difiere, con permisos opcionales.
install_file() {
    local src="$1" dst="$2" mode="${3:-0644}" owner="${4:-root:root}"
    if [ ! -f "$src" ]; then
        log_fail "archivo fuente no encontrado: $src"
        return 1
    fi
    if cmp -s "$src" "$dst" 2>/dev/null; then
        log_info "sin cambios: $dst"
    else
        install -o "${owner%:*}" -g "${owner#*:}" -m "$mode" "$src" "$dst"
        log_ok "instalado: $dst"
    fi
}
