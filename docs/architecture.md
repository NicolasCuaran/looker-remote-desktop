# Arquitectura

## Vista general

Looker tiene dos componentes desplegables y una **red overlay** que los conecta:

1. **Servidor (Jetson Nano)** — comparte su escritorio activo sobre VNC.
2. **Cliente (Windows)** — consume ese escritorio en un viewer fullscreen.
3. **Tailscale (capa de transporte)** — provee una IP estable autenticada (`100.x.y.z`) y atraviesa NAT, eliminando la necesidad de port-forwarding del router.

```
┌─────────────────────────┐                           ┌──────────────────────────┐
│   Cliente Windows       │                           │     Servidor Jetson      │
│                         │                           │                          │
│  TigerVNC viewer        │                           │  x11vnc.service          │
│  (Maximize=1, FS=1)     │ ◄─── TCP/RFB 5900 ──────► │  -display :0             │
│  PasswordFile binario   │      Tailscale tunnel     │  -auth Xauthority de GDM │
│                         │                           │                          │
│  Tailscale Windows      │                           │  Tailscale daemon (linux)│
│  100.121.237.95         │                           │  100.100.166.120         │
└─────────────────────────┘                           └──────────────────────────┘
```

## Capas y responsabilidades

### Capa 0 — Hardware

- **Jetson Nano Developer Kit**: Tegra X1 ARM64, 4 GB RAM, microSD. Sin monitor HDMI conectado fisicamente, sin teclado.
- **Antena Wi-Fi USB**: dongle TP-Link (RTL8188EUS, driver `r8188eu` in-tree).
- **Conexion fisica**: Wi-Fi de la red domestica (router con NAT, sin port-forward).

### Capa 1 — Red overlay (Tailscale)

[Tailscale](https://tailscale.com) es WireGuard administrado. Su trabajo aqui:

- **Autenticacion** — cada nodo se autoriza con la cuenta OIDC del owner.
- **Direccionamiento estable** — la Jetson queda con `100.100.166.120` permanentemente, sin importar la red Wi-Fi en la que este.
- **NAT traversal** — usa STUN para abrir UDP entre peers. Si los NATs son simetricos (raro), cae a un DERP relay TLS de Tailscale.
- **Crypto** — todo el trafico va cifrado peer-to-peer con WireGuard.

**Trade-off conocido:** Tailscale tiene un coordinator SaaS (propietario). Si te importa autocontrol completo, sustituir por [Headscale](https://github.com/juanfont/headscale) (server coordinator OSS) sin tocar los clientes.

### Capa 2 — Sesion grafica del servidor

- **GDM3** maneja el display manager con **autologin** para el usuario `jetson`. Al boot, sin teclado fisico, se levanta Xorg en `:0` y se inicia Unity (default JetPack 4.6).
- **DPMS off** persistente (`xset -dpms` via autostart). Sin esto, el X server marca el "monitor virtual" como apagado tras inactividad y los clientes VNC verian pantalla negra.
- La sesion `:0` esta protegida con **lockscreen por inactividad** (5 min default). VNC puede ver el lockscreen y el usuario teclea su pass para entrar.

### Capa 3 — Servidor VNC (x11vnc)

[x11vnc](https://github.com/LibVNC/x11vnc) es un VNC server que **comparte** un X server existente (no levanta uno propio como Xvnc). Eso es importante:

- Aprovecha la sesion `:0` real que ya manejan GDM/autologin.
- No duplica el escritorio.
- Si conectas un HDMI real, ves lo mismo que ves por VNC.

**Configuracion** (en `server/configs/x11vnc.service`):

```ini
ExecStart=/usr/bin/x11vnc \
  -display :0 \
  -auth /run/user/1000/gdm/Xauthority \
  -forever -noxdamage -repeat \
  -rfbauth /etc/x11vnc.pass \
  -rfbport 5900 -shared \
  -o /var/log/x11vnc.log
Restart=on-failure
RestartSec=10
```

- `-noxdamage` es necesario porque el driver Tegra no soporta la extension XDAMAGE limpiamente.
- `-rfbauth` lee `/etc/x11vnc.pass` (hash propietario VNC, 8 bytes, no es plaintext).
- `-shared` permite multiples viewers simultaneos.
- `Restart=on-failure` reinicia el daemon si crashea.

### Capa 4 — Cliente VNC (TigerVNC viewer)

El cliente Windows usa [TigerVNC viewer](https://tigervnc.org/), instalado via `winget install TigerVNC.TigerVNC`. El shortcut del Desktop invoca:

```
vncviewer.exe \
  -PasswordFile="C:\...\jetson-vnc.passwd" \
  -FullScreen=1 \
  -RemoteResize=1 \
  100.100.166.120::5900
```

**Por que esos flags y no otros:**

- `-PasswordFile`: autentica sin pedir el password (el archivo binario es el equivalente del `-rfbauth` del server).
- `-FullScreen=1`: abre en pantalla completa. TigerVNC aplica scaling automatico `FixedRatio` (mantiene aspect ratio).
- `-RemoteResize=1`: si el servidor cambia su resolucion (e.g. conectas un HDMI dummy plug y sube a 1920x1080), el viewer ajusta automaticamente sin reconectar.
- `-Maximize=1`, `-Scaling=...`, `-AspectFill`, `-Fit`: **NO existen en TigerVNC viewer Windows**. Son del server Xvnc o de versiones Linux. Si los pasas, el viewer cierra al instante con "No se reconoce la opcion".

## Flujo de conexion (sequence diagram)

```
Usuario          Shortcut .lnk         Tailscale          Jetson         x11vnc
   │                  │                    │                │              │
   │ doble click      │                    │                │              │
   ├─────────────────►│                    │                │              │
   │                  │ exec vncviewer.exe │                │              │
   │                  │ con args y         │                │              │
   │                  │ password binario   │                │              │
   │                  │                    │                │              │
   │                  │ TCP connect        │                │              │
   │                  │ 100.100.166.120:5900                │              │
   │                  ├───────────────────►│                │              │
   │                  │                    │ tunnel WG      │              │
   │                  │                    ├───────────────►│ accept       │
   │                  │                    │                ├─────────────►│
   │                  │ ◄────── RFB handshake (banner, security) ─────────┤
   │                  │                                                    │
   │                  │ envia hash VNC del PasswordFile                    │
   │                  ├───────────────────────────────────────────────────►│
   │                  │ ◄────── SecurityResult: OK ────────────────────────┤
   │                  │                                                    │
   │                  │ ServerInit: framebuffer 640x480                    │
   │                  │ ◄──────────────────────────────────────────────────┤
   │                  │                                                    │
   │                  │ FramebufferUpdateRequest + InputEvents continuo    │
   │                  ├──────────────────► ◄────────────────────────────── │
   │                  │                                                    │
   │ ve el escritorio │                                                    │
   │ en FullScreen    │                                                    │
   │ escalado a su    │                                                    │
   │ monitor          │                                                    │
```

## Decisiones de diseno y trade-offs

### Por que Tailscale y no OpenVPN / WireGuard a mano / port-forwarding

- **Port-forwarding** requiere acceso al router, expone el puerto al internet publico, y se rompe si cambia tu IP residencial dinamica.
- **WireGuard a mano** requiere un servidor publico con IP fija para hacer de relay, o configuracion manual de cada peer.
- **OpenVPN** es mas pesado y la latencia de NAT traversal es peor.
- **Tailscale** auto-administra todo: keys, peer discovery, NAT traversal, IP estable. Tier free para 100 devices es suficiente para casa.

### Por que x11vnc y no Xvnc/tigervnc-server

- x11vnc comparte la sesion `:0` que YA esta corriendo (autologin GDM). Cero duplicacion.
- Xvnc/tigervnc-server levanta un display X paralelo (`:1`) — perderias la sesion `:0` real y necesitarias replicar Unity dentro de `:1`. Mas pesado y la sesion `:0` "real" (que ve un monitor HDMI fisico si llegaras a conectarlo) queda desconectada de lo que ves via VNC.
- Trade-off: la resolucion de x11vnc es la del X server real. Sin HDMI fisico el driver Tegra rechaza activar el output y queda en 640×480. Solucion: scaling en el cliente, o HDMI dummy plug.

### Por que TigerVNC viewer y no RealVNC viewer

- RealVNC viewer **free** funciona solo con RealVNC cloud (RealVNC Connect), no con servers VNC clasicos como x11vnc. Requeriria suscripcion.
- TigerVNC viewer es OSS, BSD-style license, ARM/x86, soporta `-PasswordFile` con el hash propietario VNC. Cubre el caso.

### Por que NO un mouse jiggler para mantener despierta la sesion

- Mover el mouse sinteticamente periodicamente se ve raro cuando estas conectado (cursor saltando solo).
- Es una solucion a un problema que no necesitabamos resolver: con `xset -dpms` el X server **nunca** marca el monitor como apagado, asi que VNC siempre tiene framebuffer fresco. El lockscreen sigue activo por seguridad pero el viewer puede verlo y manejarlo.

## Componentes externos referidos

| Componente | Licencia | Repo |
|---|---|---|
| Tailscale (cliente Linux) | BSD-3-Clause | https://github.com/tailscale/tailscale |
| Tailscale (cliente Windows) | BSD-3-Clause | https://github.com/tailscale/tailscale |
| x11vnc | GPL-2.0 | https://github.com/LibVNC/x11vnc |
| TigerVNC viewer | GPL-2.0+ | https://github.com/TigerVNC/tigervnc |
| winget (App Installer) | MIT | https://github.com/microsoft/winget-cli |
