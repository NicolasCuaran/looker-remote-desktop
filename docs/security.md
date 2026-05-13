# Modelo de seguridad

## Resumen ejecutivo

Looker compone tres capas de seguridad:

1. **Acceso a la red overlay (Tailscale)** — autenticacion OIDC con tu cuenta, peers cifrados con WireGuard.
2. **Acceso al servicio VNC (x11vnc password)** — barrera secundaria contra peers en la misma tailnet, hash propietario VNC.
3. **Acceso a la sesion del usuario (Linux login)** — lockscreen GDM con la pass real del usuario `jetson`.

La defensa real esta en (1). Las capas (2) y (3) son defensa en profundidad.

## Capa 1: Tailscale

### Que protege
- Que peers no-autorizados alcancen la Jetson via internet.
- Confidencialidad e integridad del trafico en transito.

### Como
- Cada nodo se autentica con tu cuenta OIDC (Google, GitHub, Microsoft, etc.).
- Tailscale auto-administra pre-shared keys WireGuard rotadas.
- Sin autenticarse, la IP `100.x.y.z` de la Jetson no es alcanzable desde fuera de la tailnet — Tailscale instala reglas en su daemon que rechazan trafico de peers desconocidos.

### Limitaciones
- El **coordinator de Tailscale** (el servicio SaaS que distribuye llaves entre peers) es propietario. Si necesitas autocontrol total, sustituye por [Headscale](https://github.com/juanfont/headscale) (server coordinator OSS, mismo protocolo).
- Si **alguien compromete tu cuenta Tailscale** (e.g. roba tu sesion OIDC), puede agregar dispositivos a tu tailnet y acceder a la Jetson. Mitigaciones:
  - Activa 2FA en tu cuenta OIDC.
  - Activa `Device approval` en el panel de Tailscale (los nuevos dispositivos requieren aprobacion manual).
  - Activa `Key expiry` (default 180 dias) — fuerza reautenticacion periodica.

## Capa 2: VNC password

### Que protege
- Que peers DENTRO de tu tailnet (e.g. otra laptop tuya o de un familiar autorizado) accedan al desktop sin saberlo.

### Como
- `/etc/x11vnc.pass` contiene un hash propietario VNC (DES con key fija, 8 bytes).
- TigerVNC viewer envia el hash de su password en el handshake RFB.
- Es la autenticacion del **protocolo VNC clasico** (RFB v3.8 `SecurityType=VncAuth`).

### Limitaciones
- El password VNC esta limitado a **8 caracteres** por el protocolo clasico.
- El hash es debil: dado el archivo `.passwd` se puede recuperar el password con bruteforce ofline en segundos (con `john` u otros).
- El archivo binario por si solo NO autentica al cliente — solo provee el material para responder al desafio del server. Si alguien lo roba pero no tiene acceso al servidor (porque no esta en la tailnet), no sirve para nada.

### Si se filtra el password file
- Cambialo en el server: `sudo rm /etc/x11vnc.pass && sudo VNC_PASSWORD='nuevo8c' server/install-server.sh && sudo systemctl restart x11vnc.service`.
- Regenera el `.passwd` en cada cliente.

### Reforzar (opcional)
Si te importa mas, modifica `server/configs/x11vnc.service` para usar **TLS + VeNCrypt** en lugar del SecurityType clasico:

```ini
ExecStart=/usr/bin/x11vnc ... -ssl SAVE -rfbport 5900 ...
```

Genera un cert con `x11vnc -sslGenCert` y cofigurar el cliente para confiar en el. Esto cifra el RFB y refuerza la autenticacion mas alla del hash debil. (Aun asi, el tunel Tailscale ya cifra todo, asi que el beneficio neto es marginal.)

## Capa 3: Linux session lock

### Que protege
- Si alguien atraviesa las dos capas anteriores y abre el viewer, encuentra el **lockscreen de la sesion `:0`**.
- El lockscreen pide el password real del usuario `jetson` (configurable via `passwd` en Linux).

### Como
- GDM3 con lockscreen por inactividad (5 min default).
- El lockscreen es la pantalla de login GNOME estandar — bcrypt + PAM stack.

### Limitaciones
- Si dejas la sesion desbloqueada (acabas de usarla) y alguien atraviesa las dos capas anteriores, tiene acceso inmediato.
- El password sudo del usuario `jetson` es lo que protege todo. **No uses una pass debil** ni la reuses con otros servicios.

## Que NO esta protegido

- **Modificacion del SD card** — alguien con acceso fisico al SD card puede montarlo en otro PC y leer/modificar todo (incluyendo `/etc/x11vnc.pass`, claves Tailscale en `/var/lib/tailscale/`, etc.). El cifrado del SD card (LUKS) NO esta configurado por Looker.
- **Compromiso del repo del cliente** — si tu repo local en Windows tiene `client/secrets/jetson-vnc.passwd` y alguien con acceso a tu Windows lo copia, puede usarlo (asumiendo que tambien atraviesa Tailscale). Vide capa 1.
- **Side-channel attacks** — Looker no protege contra timing attacks, electromagnetismo, etc. Esto es un setup casero, no un bastion militar.

## Recomendaciones operativas

1. **Activa 2FA en tu cuenta Tailscale**.
2. **Activa `Device approval`** para que nuevos dispositivos requieran aprobacion manual.
3. **Mantén la Jetson actualizada** (`sudo apt update && sudo apt upgrade` — pero NUNCA `apt full-upgrade` ni `do-release-upgrade` en JetPack 4.6, rompe el kernel Tegra).
4. **Pass sudo fuerte** para el usuario `jetson` — `sudo passwd jetson` y elige algo de >12 chars con mix.
5. **No expongas el puerto 5900 al internet publico** (`-listen 100.x.y.z` en el service unit para forzar bind solo a Tailscale).
6. **Revisa logs periodicamente**: `sudo journalctl -u x11vnc -n 100 --since '24 hours ago'`.

## Hardening avanzado (opcional)

### Limitar x11vnc al interfaz Tailscale unicamente

Edita `/etc/systemd/system/x11vnc.service`:

```ini
ExecStart=/usr/bin/x11vnc -display :0 -auth /run/user/1000/gdm/Xauthority \
    -listen 100.100.166.120 \                      # ← solo escucha en la IP Tailscale
    -forever -noxdamage -repeat \
    -rfbauth /etc/x11vnc.pass -rfbport 5900 -shared \
    -o /var/log/x11vnc.log
```

`systemctl daemon-reload && systemctl restart x11vnc.service`.

Ahora la LAN (`192.168.1.7:5900`) ya no responde. Solo Tailscale.

### Auditar accesos

x11vnc deja un log con cada cliente que se conecta. Para alertar via email/Telegram:

```bash
# script de ejemplo
tail -F /var/log/x11vnc.log | grep --line-buffered "Got connection from" | while read line; do
    curl -s "https://api.telegram.org/bot$TOKEN/sendMessage?chat_id=$CHAT&text=$line"
done
```

### Cifrar el SD card

Reflashear con [`disk-encryption` script de NVIDIA](https://docs.nvidia.com/jetson/archives/r35.4.1/DeveloperGuide/SD/Bootloader/DiskEncryption.html). Out of scope de Looker.

## Reportar vulnerabilidades

Si encuentras un problema de seguridad, **NO** abras un Issue publico. Manda detalles privadamente al maintainer (contacto en el README principal).
