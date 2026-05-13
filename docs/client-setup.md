# Setup del cliente (Windows)

Esta guia configura un **PC Windows 10/11** como cliente Looker. Tiempo estimado: ~5 minutos.

## Prerequisites

- Windows 10 (build 1809+) o Windows 11.
- `winget` (App Installer) instalado. Verifica con:
  ```powershell
  winget --version
  ```
  Si falta, instalalo desde Microsoft Store: "App Installer".
- Cuenta Tailscale (la misma que autorizaste en la Jetson).
- El servidor Jetson ya configurado y autenticado en tu tailnet (ver [`server-setup.md`](server-setup.md)).

## 1. Clonar el repo

```powershell
# en cualquier carpeta, recomiendo Documents o tu Desktop
cd $HOME\Documents
git clone https://github.com/<OWNER>/looker-remote-desktop.git
cd looker-remote-desktop
```

## 2. Configurar la conexion

Edita `client\config\connection.json` para apuntar a tu Jetson:

```json
{
  "host": "100.100.166.120",
  "hostname": "jetson-nano",
  "port": 5900,
  "linuxUser": "jetson",
  "shortcutName": "Jetson Nano",
  "viewer": {
    "fullScreen": true,
    "remoteResize": true,
    "passwordFile": "client/secrets/jetson-vnc.passwd"
  }
}
```

Cambia `host` por la IP Tailscale de tu Jetson (`tailscale ip -4` te la da en el servidor).

## 3. Copiar el password file

El installer del servidor ya genero un archivo binario en la Jetson (`/etc/x11vnc.pass`, mode 0600 root). Copia ese archivo a tu Windows como `client\secrets\jetson-vnc.passwd`.

Opciones:

### Opcion A — Via SCP

```powershell
scp jetson@100.100.166.120:/etc/x11vnc.pass client\secrets\jetson-vnc.passwd
```

(Requiere sudo en la Jetson para leer `/etc/x11vnc.pass`. Como alternativa, regenera el archivo en `/tmp/` con permisos abiertos y borralo despues.)

### Opcion B — Regenerar localmente en la Jetson

```bash
# en la Jetson, como el usuario jetson:
x11vnc -storepasswd 'TUPASS' /tmp/looker-passwd && \
  scp /tmp/looker-passwd usuario@windows:/path/to/looker-remote-desktop/client/secrets/jetson-vnc.passwd && \
  rm /tmp/looker-passwd
```

### Opcion C — Generar uno nuevo desde Windows

Si ya tienes TigerVNC instalado, su `vncpasswd.exe` puede generar el archivo:

```powershell
& "C:\Program Files\TigerVNC\vncpasswd.exe" client\secrets\jetson-vnc.passwd
```

(Pero asegurate de usar **el mismo password** que esta en `/etc/x11vnc.pass` de la Jetson, o cambia el del servidor con `x11vnc -storepasswd ...` y reinicia x11vnc.)

## 4. Correr el installer

```powershell
.\client\install.ps1
```

Salida esperada:

```
============================================================
 Looker - Remote Access Installer
============================================================

[0/6] Cargando configuracion...
  OK  config cargada desde client\config\connection.json
[1/6] Verificando prerequisites...
  OK  winget detectado: C:\Users\...\winget.exe
  OK  password file presente: client\secrets\jetson-vnc.passwd
[2/6] Instalando TigerVNC viewer...
  OK  TigerVNC instalado (o ya presente)
[3/6] Instalando Tailscale...
  OK  Tailscale instalado (o ya presente)
[4/6] Verificando el archivo de password local...
[5/6] Buscando vncviewer.exe...
  OK  vncviewer.exe -> C:\Program Files\TigerVNC\vncviewer.exe
[6/6] Creando acceso directo en el Desktop...
  OK  shortcut creado: C:\...\Desktop\Jetson Nano.lnk
============================================================
 Instalacion completa
============================================================
```

Durante los pasos 2 y 3, **Windows puede abrir un prompt UAC** para autorizar la instalacion. Dale "Si".

## 5. Autenticar Tailscale Windows

Click en el icono de Tailscale del **system tray** (junto al reloj) -> **Log in**. Te abre el navegador para autenticar con tu cuenta. Usa **la misma cuenta** que autorizaste en la Jetson.

Verificacion:

```powershell
& "C:\Program Files\Tailscale\tailscale.exe" status
```

Debe listar `jetson-nano` con `100.x.y.z` como peer.

## 6. Doble-click al shortcut

En tu Desktop hay un icono **"Jetson Nano"**. Doble click. TigerVNC se conecta automaticamente y abre el escritorio en **pantalla completa**.

### Atajos del viewer (despues de conectar)

- **F8** abre el menu de TigerVNC.
- F8 -> **Exit Full Screen** vuelve a ventana.
- F8 -> **Send Ctrl+Alt+Del** util para desbloquear si la sesion remota lo pide.
- F8 -> **Disconnect** cierra la sesion VNC.

## Sobre la resolucion (importante)

El driver propietario NVIDIA Tegra para JetPack 4.6 rechaza activar el output HDMI cuando no detecta un cable fisico. El X server de la Jetson queda en **640×480**. El `-FullScreen=1` del shortcut hace que TigerVNC viewer escale automaticamente la imagen 640×480 al tamaño de tu monitor manteniendo aspect ratio (4:3) — vas a ver barras negras a los lados si tu monitor es 16:9 pero todo el contenido es visible y grande.

**Solucion hardware definitiva (opcional, ~5 USD):** conectar un "HDMI dummy plug" al puerto HDMI de la Jetson. El driver detecta "monitor conectado" via EDID y sube a 1920×1080. Con `-RemoteResize=1` ya activo en el shortcut, el viewer se ajusta automaticamente.

## Replicar en otra PC

El repo es portatil. En cualquier otra Windows:

```powershell
git clone https://github.com/<OWNER>/looker-remote-desktop.git
cd looker-remote-desktop
# copiar tu jetson-vnc.passwd a client/secrets/
.\client\install.ps1
```

Pero **cada PC necesita autenticar su propio cliente Tailscale** (paso 5).

## Rollback / desinstalar

```powershell
.\client\uninstall.ps1                    # solo el shortcut
.\client\uninstall.ps1 -RemovePackages    # tambien TigerVNC + Tailscale via winget uninstall
```

## Troubleshooting

| Sintoma | Solucion |
|---|---|
| El shortcut no abre nada | Verifica que la ruta en `Properties -> Target` apunta a `vncviewer.exe`. Si no, reejecuta `client\install.ps1`. |
| `vncviewer` arranca y cierra al instante | Tiene un flag invalido en `Arguments`. Solo son validos: `-PasswordFile`, `-FullScreen=1`, `-RemoteResize=1`, `-CompressLevel`, `-QualityLevel`. NO `-Maximize`, `-Scaling=...`, `-AspectFill`. |
| Conecta pero la pantalla esta negra | Probablemente DPMS off no esta activo en el server. Verifica que existe `~/.config/autostart/disable-screen-blanking.desktop` en la Jetson. |
| `Unable to connect: connection refused` | El servidor no esta autenticado en Tailscale, o `x11vnc.service` no esta activo. Verifica `tailscale status` en ambos lados y `systemctl is-active x11vnc` en la Jetson. |

Mas en [`docs/troubleshooting.md`](troubleshooting.md).
