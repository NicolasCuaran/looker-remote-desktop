#!/usr/bin/env bash
# =============================================================================
# Looker - Server Installer (Jetson Nano / JetPack 4.6.x / Ubuntu 18.04 ARM64)
#
# Idempotente. Setupea:
#   - Tailscale (paquete oficial)
#   - x11vnc (apt) + systemd unit + password file en /etc/x11vnc.pass
#   - GDM3 autologin para el usuario actual (asi la sesion :0 esta lista al boot)
#   - DPMS off persistente via autostart (~/.config/autostart/)
#
# Uso:
#   sudo ./install-server.sh                  # password VNC se pide interactivo
#   sudo VNC_PASSWORD='miclave' ./install-server.sh   # no interactivo
#
# Despues del run, abre la URL que imprime tailscale para autorizar el dispositivo.
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/utils.sh
. "${SCRIPT_DIR}/lib/utils.sh"

log_header "Looker - Server Installer (Jetson Nano)"

# ----- Step 0: prereqs -----
log_step "0/7" "Validando entorno..."
require_root "$@"

if ! is_jetson; then
    log_warn "Este sistema NO se identifica como Jetson (puede ser otro Linux ARM/x86)."
    log_warn "El script puede funcionar parcialmente; los servicios systemd son genericos."
    log_warn "Si quieres continuar, exporta LOOKER_FORCE=1 y vuelve a ejecutar."
    if [ "${LOOKER_FORCE:-}" != "1" ]; then
        exit 2
    fi
fi

# Detect the desktop user (the one whose :0 session we'll share). Default to UID 1000.
DESKTOP_USER="${SUDO_USER:-jetson}"
DESKTOP_UID="$(id -u "$DESKTOP_USER" 2>/dev/null || echo 1000)"
DESKTOP_HOME="$(getent passwd "$DESKTOP_USER" | cut -d: -f6)"
[ -z "$DESKTOP_HOME" ] && DESKTOP_HOME="/home/$DESKTOP_USER"
log_ok "usuario de escritorio: $DESKTOP_USER (uid=$DESKTOP_UID, home=$DESKTOP_HOME)"

# ----- Step 1: apt update + base packages -----
log_step "1/7" "Actualizando indice de paquetes..."
apt-get update -qq
log_ok "apt index actualizado"

log_step "1.5/7" "Instalando paquetes base..."
ensure_pkg curl
ensure_pkg gnupg
ensure_pkg x11vnc
ensure_pkg dbus-x11

# ----- Step 2: Tailscale -----
log_step "2/7" "Instalando Tailscale (repo oficial)..."
if ! command -v tailscale >/dev/null 2>&1; then
    # Detect Ubuntu codename (bionic for JetPack 4.6)
    CODENAME="$(lsb_release -cs 2>/dev/null || echo bionic)"
    curl -fsSL "https://pkgs.tailscale.com/stable/ubuntu/${CODENAME}.noarmor.gpg" \
        | tee /usr/share/keyrings/tailscale-archive-keyring.gpg >/dev/null
    curl -fsSL "https://pkgs.tailscale.com/stable/ubuntu/${CODENAME}.tailscale-keyring.list" \
        | tee /etc/apt/sources.list.d/tailscale.list >/dev/null
    apt-get update -qq
    ensure_pkg tailscale
else
    log_info "tailscale ya instalado: $(tailscale version 2>/dev/null | head -1)"
fi
systemctl enable --now tailscaled >/dev/null 2>&1 || true
log_ok "tailscaled service enabled"

# ----- Step 3: VNC password -----
log_step "3/7" "Configurando password VNC..."
if [ ! -f /etc/x11vnc.pass ]; then
    if [ -z "${VNC_PASSWORD:-}" ]; then
        printf "  Introduce el password VNC (max 8 chars, se usara para conectar): "
        read -r -s VNC_PASSWORD
        printf '\n'
    fi
    # Truncar a 8 chars (limite del protocolo VNC clasico)
    VNC_PASSWORD="${VNC_PASSWORD:0:8}"
    tmpfile="$(mktemp)"
    x11vnc -storepasswd "$VNC_PASSWORD" "$tmpfile" >/dev/null
    install -o root -g root -m 0600 "$tmpfile" /etc/x11vnc.pass
    rm -f "$tmpfile"
    log_ok "password almacenado en /etc/x11vnc.pass"

    # Tambien escribimos una copia compartible al directorio del repo (si existe)
    if [ -d "${SCRIPT_DIR}/../client/secrets" ]; then
        install -o "$DESKTOP_USER" -g "$DESKTOP_USER" -m 0600 /etc/x11vnc.pass "${SCRIPT_DIR}/../client/secrets/jetson-vnc.passwd"
        log_ok "copia para el cliente: ${SCRIPT_DIR}/../client/secrets/jetson-vnc.passwd"
    fi
else
    log_info "password VNC existente en /etc/x11vnc.pass (no se sobrescribe). Borra el archivo y reejecuta para rotar."
fi

# ----- Step 4: x11vnc systemd unit -----
log_step "4/7" "Instalando systemd unit x11vnc.service..."
install_file "${SCRIPT_DIR}/configs/x11vnc.service" /etc/systemd/system/x11vnc.service 0644 root:root
# Patch the Xauthority path to point at the actual desktop user's runtime dir
sed -i "s#/run/user/[0-9]\+/gdm/Xauthority#/run/user/${DESKTOP_UID}/gdm/Xauthority#g" /etc/systemd/system/x11vnc.service
systemctl daemon-reload
systemctl enable x11vnc.service >/dev/null
log_ok "x11vnc.service enabled"

# ----- Step 5: GDM autologin -----
log_step "5/7" "Configurando autologin GDM3 para $DESKTOP_USER..."
if [ -f /etc/gdm3/custom.conf ]; then
    if ! grep -q "AutomaticLogin=$DESKTOP_USER" /etc/gdm3/custom.conf; then
        cp -n /etc/gdm3/custom.conf "/etc/gdm3/custom.conf.bak.$(date +%s)" || true
        cat > /etc/gdm3/custom.conf <<EOF
# Managed by Looker (server/install-server.sh) - autologin for headless VNC.

[daemon]
AutomaticLoginEnable=true
AutomaticLogin=$DESKTOP_USER
WaylandEnable=false

[security]

[xdmcp]

[chooser]

[debug]
EOF
        log_ok "autologin configurado (backup del original guardado)"
    else
        log_info "autologin ya estaba configurado para $DESKTOP_USER"
    fi
else
    log_warn "/etc/gdm3/custom.conf no existe — GDM3 puede no estar en uso."
fi

# ----- Step 6: DPMS off autostart -----
log_step "6/7" "Instalando autostart 'disable-screen-blanking'..."
AUTOSTART_DIR="${DESKTOP_HOME}/.config/autostart"
sudo -u "$DESKTOP_USER" mkdir -p "$AUTOSTART_DIR"
install -o "$DESKTOP_USER" -g "$DESKTOP_USER" -m 0644 \
    "${SCRIPT_DIR}/configs/disable-screen-blanking.desktop" \
    "${AUTOSTART_DIR}/disable-screen-blanking.desktop"
log_ok "autostart: ${AUTOSTART_DIR}/disable-screen-blanking.desktop"

# Apply DPMS off live to current :0 if a session is running
if pgrep -u "$DESKTOP_USER" Xorg >/dev/null 2>&1; then
    sudo -u "$DESKTOP_USER" \
        DISPLAY=:0 \
        XAUTHORITY="/run/user/${DESKTOP_UID}/gdm/Xauthority" \
        bash -c 'xset s off; xset -dpms; xset s noblank' 2>/dev/null || true
    log_info "DPMS off aplicado a la sesion :0 actual"
fi

# ----- Step 7: start x11vnc -----
log_step "7/7" "Iniciando x11vnc..."
systemctl restart x11vnc.service
sleep 2
if systemctl is-active --quiet x11vnc.service; then
    log_ok "x11vnc.service activo"
else
    log_warn "x11vnc.service no esta active — revisa: journalctl -u x11vnc -n 30"
fi

# ----- Final notice + Tailscale up -----
log_header "Instalacion completa"
echo
log_info "Para activar Tailscale ejecuta:"
echo "    sudo tailscale up --ssh --hostname=$(hostname)"
echo
log_info "El comando imprime una URL — abrela en cualquier navegador y autentica con tu cuenta Tailscale."
echo
log_info "Una vez autenticada la Jetson, obtienes su IP con:"
echo "    tailscale ip -4"
echo
log_info "Esa IP es la que va en client/config/connection.json del cliente."
echo
