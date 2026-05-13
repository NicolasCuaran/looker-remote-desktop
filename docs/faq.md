# FAQ

## ¿Puedo usar Looker con otros dispositivos, no solo Jetson Nano?

Si — el cliente Windows no asume nada del hardware del server. El installer del server (`server/install-server.sh`) detecta si esta corriendo en Tegra, pero puedes forzar otros Linux con `LOOKER_FORCE=1`. Adapta solo el path del Xauthority en el service unit si tu UID o display manager difiere.

## ¿Funciona con Jetson Xavier / Orin / TX2?

Si, los Jetson mas nuevos suelen tener mejor soporte de driver y puede que activen HDMI sin dummy plug. Probado oficialmente solo en Nano JetPack 4.6.

## ¿Necesito una cuenta paga de Tailscale?

No. El tier free permite hasta **100 dispositivos**, suficiente para cualquier setup casero. No hay limites de bandwidth.

## ¿Tailscale es realmente open source?

**El cliente** es OSS (BSD-3-Clause). **El coordinator** (el servidor que distribuye llaves) es propietario. Si te importa autocontrol completo, sustituye el coordinator por [Headscale](https://github.com/juanfont/headscale) sin tocar los clientes Tailscale.

## ¿Por que no usaron WireGuard puro?

WireGuard puro requiere un servidor con IP publica fija para hacer de relay, o configuracion manual de cada peer. Tailscale automatiza todo eso (auto-discovery, NAT traversal, rotacion de keys). Si quieres WireGuard puro, ese es un proyecto distinto.

## ¿Por que VNC y no RDP / SPICE / NoMachine?

- **RDP** sobre Linux requiere xrdp + reconfiguraciones complejas. No comparte la sesion existente: levanta una nueva.
- **SPICE** esta optimizado para VMs, no para escritorios bare-metal.
- **NoMachine** es proprietary y la version free tiene limites.
- **VNC** es el estandar abierto mas simple, x11vnc comparte la sesion `:0` directamente.

## ¿Por que el escritorio se ve a 640×480?

El driver propietario NVIDIA Tegra rechaza activar el output HDMI sin un monitor fisico conectado. Es una limitacion del driver, no de Looker. Soluciones:

1. **`-FullScreen=1` del viewer** (default) escala la imagen automaticamente.
2. **HDMI dummy plug fisico (~5 USD)** engana al driver — al ponerlo, el desktop sube a 1920×1080.

Detalles en [`docs/troubleshooting.md`](troubleshooting.md#resolucion-640x480--desktop-muy-chico).

## ¿Cuantos clientes pueden conectarse a la vez?

Multiples — x11vnc se ejecuta con `-shared`. Todos ven la misma sesion `:0` y comparten el control del mouse y teclado.

## ¿Funciona desde un movil?

Si. Instala Tailscale (Android / iOS) y autentica con tu cuenta, luego instala cualquier VNC viewer (bVNC, RealVNC Viewer, etc.) y conecta a `100.100.166.120:5900` con tu password.

## ¿Puedo usar el password VNC con caracteres especiales o mayusculas?

Si, pero **maximo 8 caracteres** — limite del protocolo VNC clasico. Caracteres ASCII imprimibles son seguros; UTF-8 puede dar resultados inconsistentes entre clientes.

## ¿La sesion sigue activa si me desconecto?

Si. x11vnc tiene `-forever`: sigue corriendo y aceptando reconexiones. La sesion `:0` no se cierra cuando desconectas el viewer — sigue con tus apps abiertas.

## ¿Que pasa si reinicio la Jetson?

Todo levanta solo al boot:
- GDM con autologin entra como `jetson`.
- `tailscaled.service` enabled reconecta a la tailnet.
- `x11vnc.service` enabled inicia despues de `display-manager.service`.
- `~/.config/autostart/disable-screen-blanking.desktop` desactiva DPMS.

En ~60-90 segundos esta lista para aceptar conexiones.

## ¿Como agrego soporte para varios Jetsons?

Crea un `connection.json` por cada Jetson:

```
client/config/connection-A.json
client/config/connection-B.json
```

Y corre el installer apuntando a cada uno:

```powershell
.\client\install.ps1 -ConfigPath client\config\connection-A.json
.\client\install.ps1 -ConfigPath client\config\connection-B.json
```

Cada uno crea un shortcut distinto si `shortcutName` es distinto en cada config.

## ¿Como rotar el password VNC sin downtime?

```bash
# en la Jetson:
sudo x11vnc -storepasswd 'nuevo8c' /etc/x11vnc.pass.new
sudo mv /etc/x11vnc.pass.new /etc/x11vnc.pass
sudo systemctl restart x11vnc.service
```

Las sesiones VNC existentes se desconectan (el restart corta). Reconectan con el nuevo password.

## ¿Como funciona la persistencia tras el reboot?

Service units habilitados (`systemctl enable ...`):
- `tailscaled.service` — reconecta el tunnel.
- `x11vnc.service` — restartea con `Restart=on-failure RestartSec=10`.
- `gdm3.service` — display manager activo.

Autostart de usuario:
- `~/.config/autostart/disable-screen-blanking.desktop` — aplica `xset -dpms` cada vez que la sesion `:0` arranca.

Tailscale tambien guarda su estado en `/var/lib/tailscale/`: la key del peer no expira (default 180 dias). Una vez autenticado, sobrevive reboots indefinidamente.

## ¿Que hago si Tailscale cambia mi IP `100.x.y.z`?

No deberia cambiar — Tailscale asigna IPs estables por device. Si por algun motivo lo hace (e.g. recreaste el peer), actualiza el `host` en `client/config/connection.json` y reejecuta `client/install.ps1`.

## ¿Looker funciona con IPv6?

Tailscale ofrece IPv6 (`fd7a:115c:...`) ademas de IPv4. El cliente Windows acepta tanto IPv4 como IPv6 en el campo `host` del `connection.json`. No probado oficialmente, pero deberia funcionar.

## ¿Por que el repo se llama "looker-remote-desktop" y no "looker"?

Para que el slug del repo describa concretamente que hace al primer vistazo. Internamente el sistema se llama Looker.
