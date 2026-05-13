#!/usr/bin/env bash
# Looker - revierte los cambios de install-server.sh.
# No desinstala apt packages por defecto (-p para hacerlo).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/utils.sh
. "${SCRIPT_DIR}/lib/utils.sh"

REMOVE_PKGS=0
while [ $# -gt 0 ]; do
    case "$1" in
        -p|--remove-packages) REMOVE_PKGS=1 ;;
        -h|--help) echo "Usage: $0 [--remove-packages]"; exit 0 ;;
        *) log_warn "ignored: $1" ;;
    esac
    shift
done

log_header "Looker - Server Uninstaller"
require_root "$@"

log_step "1/5" "Stop & disable x11vnc.service..."
systemctl stop x11vnc.service 2>/dev/null || true
systemctl disable x11vnc.service 2>/dev/null || true
rm -f /etc/systemd/system/x11vnc.service
systemctl daemon-reload
log_ok "x11vnc.service removido"

log_step "2/5" "Quitando password VNC..."
rm -f /etc/x11vnc.pass
log_ok "/etc/x11vnc.pass borrado"

log_step "3/5" "Restaurando GDM3 custom.conf..."
LATEST_BACKUP="$(ls -t /etc/gdm3/custom.conf.bak.* 2>/dev/null | head -1)"
if [ -n "$LATEST_BACKUP" ]; then
    cp -f "$LATEST_BACKUP" /etc/gdm3/custom.conf
    log_ok "restaurado desde $LATEST_BACKUP"
else
    log_info "no hay backup; dejando custom.conf como esta"
fi

log_step "4/5" "Quitando autostart de disable-screen-blanking..."
DESKTOP_USER="${SUDO_USER:-jetson}"
DESKTOP_HOME="$(getent passwd "$DESKTOP_USER" | cut -d: -f6)"
[ -z "$DESKTOP_HOME" ] && DESKTOP_HOME="/home/$DESKTOP_USER"
rm -f "${DESKTOP_HOME}/.config/autostart/disable-screen-blanking.desktop"
log_ok "autostart removido"

if [ "$REMOVE_PKGS" -eq 1 ]; then
    log_step "5/5" "Desinstalando apt packages..."
    DEBIAN_FRONTEND=noninteractive apt-get remove -y x11vnc tailscale >/dev/null
    apt-get autoremove -y >/dev/null
    rm -f /etc/apt/sources.list.d/tailscale.list /usr/share/keyrings/tailscale-archive-keyring.gpg
    log_ok "packages removidos"
else
    log_step "5/5" "Conservando packages (usa --remove-packages para borrarlos)"
fi

log_header "Uninstall completo"
log_info "Tailscale logout opcional:  sudo tailscale logout"
