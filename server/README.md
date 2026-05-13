# Looker - Server (Jetson Nano)

Scripts que configuran un **NVIDIA Jetson Nano** (o equivalente Linux ARM/x86 con GDM3) como servidor de escritorio remoto al que conectarse via **Tailscale + x11vnc**.

## Que instala

| Componente | Funcion |
|---|---|
| `tailscale` (paquete oficial) | Red overlay autenticada, NAT traversal, IP estable `100.x.y.z` |
| `x11vnc` (apt) | Server VNC que comparte la sesion X `:0` ya iniciada por el usuario |
| `x11vnc.service` (systemd) | Levanta x11vnc al boot y lo restartea ante fallos |
| GDM3 autologin | Sesion grafica `:0` lista sin teclado fisico |
| `disable-screen-blanking.desktop` | Autostart que aplica `xset -dpms` para que el monitor virtual nunca se apague |

## Requisitos

- Jetson Nano con **JetPack 4.6.x** (L4T R32.7.1, Ubuntu 18.04 bionic, kernel 4.9-tegra), o sistema similar Ubuntu 18.04 ARM64 con GDM3.
- Acceso `sudo`.
- Conexion a internet (para `apt update` y descargar Tailscale).

## Uso

Desde la propia Jetson, en una terminal:

```bash
git clone https://github.com/<owner>/looker-remote-desktop.git
cd looker-remote-desktop/server
sudo ./install-server.sh
```

El script:

1. Detecta que esta corriendo en una Jetson (chequea `/proc/device-tree/model`).
2. Identifica el usuario de escritorio (el que tiene UID 1000 y session GDM).
3. Instala los packages base.
4. Agrega el repo oficial de Tailscale y lo instala.
5. Te pide el password VNC interactivamente (max 8 chars). Tambien lo puedes pasar via `VNC_PASSWORD=...` env var.
6. Despliega los systemd units y autostart files.
7. Aplica la config en vivo si la sesion `:0` esta corriendo.

Al terminar, te muestra la URL para autorizar el dispositivo en tu cuenta Tailscale.

### Variables de entorno opcionales

| Variable | Default | Proposito |
|---|---|---|
| `VNC_PASSWORD` | (prompt) | Password VNC en plaintext (max 8 chars). Si esta seteada, el script no pregunta. |
| `LOOKER_FORCE` | `0` | Si vale `1`, ignora la verificacion de "es Jetson?" y continua en otros sistemas. |

## Validar la instalacion

```bash
systemctl is-active tailscaled x11vnc          # ambos: active
ss -tlnp | grep 5900                            # x11vnc escuchando
tailscale ip -4                                 # IP de la tailnet
```

## Desinstalar

```bash
sudo ./uninstall-server.sh                  # remueve servicios y config
sudo ./uninstall-server.sh --remove-packages   # tambien apt-remove x11vnc + tailscale
```

`uninstall-server.sh` intenta restaurar el backup mas reciente de `/etc/gdm3/custom.conf` (creado en cada install).

## Por que no resoluciones altas

Cuando no hay un monitor HDMI fisico conectado, el driver propietario NVIDIA Tegra para JetPack 4.6 (L4T R32) mantiene `HDMI-0 disconnected` y el X server queda en **640×480**. **No se puede forzar** con `CustomEDID`, `ConnectedMonitor`, `UseEDID=false` ni opciones similares — el driver ignora todo eso sin un EDID real proveniente del hardware.

Soluciones validas:

1. **HDMI dummy plug fisico (~5 USD)** — engana al detector hardware, el driver activa el output a la resolucion del EDID del dummy (tipicamente 1920×1080).
2. **Scaling en el cliente VNC** — TigerVNC viewer con `-FullScreen=1` escala automaticamente manteniendo aspect ratio. Esta es la solucion default del cliente Looker.
3. **Reemplazar el stack VNC por Xvnc** — requiere abandonar la sesion `:0` real y arrancar un display virtual con su propio framebuffer. Cambios mayores, no implementado por defecto.

## Como comparte la sesion x11vnc

El service unit (`configs/x11vnc.service`) hace:

```
x11vnc -display :0 \
       -auth /run/user/${UID}/gdm/Xauthority \
       -forever -noxdamage -repeat \
       -rfbauth /etc/x11vnc.pass \
       -rfbport 5900 -shared \
       -o /var/log/x11vnc.log
```

- `-display :0`: comparte la sesion X que ya esta corriendo (no crea una nueva).
- `-auth ...`: lee el cookie X que GDM dejo para el usuario.
- `-forever`: sigue escuchando despues de que un cliente desconecta.
- `-noxdamage`: workaround para el driver Tegra (que no soporta XDAMAGE bien).
- `-rfbauth`: usa el password file generado con `x11vnc -storepasswd`.
- `-shared`: permite multiples viewers conectados al mismo tiempo.
- `-o /var/log/x11vnc.log`: logs persistentes.

## Seguridad

- **El password VNC** (`/etc/x11vnc.pass`) es solo un hash propietario debil (DES-XOR, 8 bytes). Su unica responsabilidad es evitar que peers en la misma tailnet entren por accidente.
- **La autenticacion fuerte** la provee **Tailscale**: la IP `100.x.y.z` solo es alcanzable desde dentro de tu tailnet, autenticada con tu cuenta OIDC.
- El service de x11vnc escucha en `0.0.0.0:5900`. Esto significa que tambien acepta conexiones en la LAN (`192.168.x.y`). Si quieres limitar a la tailnet solamente, agrega `-listen 100.100.166.120` al `ExecStart` del service unit (sustituye por la IP Tailscale real de tu Jetson).

## Archivos que toca este installer

```
/etc/systemd/system/x11vnc.service
/etc/x11vnc.pass
/etc/gdm3/custom.conf                (backup en .bak.<timestamp>)
/usr/share/keyrings/tailscale-archive-keyring.gpg
/etc/apt/sources.list.d/tailscale.list
${HOME}/.config/autostart/disable-screen-blanking.desktop
```

Apt packages: `x11vnc`, `tailscale`, `dbus-x11`, `curl`, `gnupg`.
