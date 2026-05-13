# Troubleshooting

Sintomas comunes y como diagnosticarlos.

## Indice

- [El shortcut no abre nada](#el-shortcut-no-abre-nada)
- [VNC viewer arranca y cierra al instante](#vnc-viewer-arranca-y-cierra-al-instante)
- [Pantalla negra en el viewer](#pantalla-negra-en-el-viewer)
- [Resolucion 640x480 / desktop muy chico](#resolucion-640x480--desktop-muy-chico)
- ["Unable to connect: connection refused"](#unable-to-connect-connection-refused)
- ["Authentication failed" / pide password](#authentication-failed--pide-password)
- [Lag / latencia alta](#lag--latencia-alta)
- [Despues de boot, no puedo conectar](#despues-de-boot-no-puedo-conectar)
- [Tailscale dice "Logged out" en la Jetson](#tailscale-dice-logged-out-en-la-jetson)

---

## El shortcut no abre nada

1. Click derecho en el `.lnk` -> Properties -> verifica `Target` y `Arguments`.
2. Si `Target` no es la ruta de `vncviewer.exe`, reejecuta `client\install.ps1`.
3. Si `Arguments` tiene flags raros, repara reejecutando el installer.

```powershell
# Inspeccionar el shortcut desde PowerShell:
$lnk = (New-Object -ComObject WScript.Shell).CreateShortcut("$([Environment]::GetFolderPath('Desktop'))\Jetson Nano.lnk")
$lnk.TargetPath
$lnk.Arguments
```

## VNC viewer arranca y cierra al instante

TigerVNC viewer Windows rechaza opciones desconocidas y sale con exit code 1. **Las unicas flags validas** son `-PasswordFile`, `-FullScreen`, `-RemoteResize`, `-Shared`, `-CompressLevel`, `-QualityLevel`, `-PreferredEncoding`, y similares de calidad/encoding.

**Flags que rompen y NO existen** en el viewer Windows (son del server Xvnc):

- `-Maximize=1`
- `-Scaling=FixedRatio` / `-Scaling=AspectFill` / `-Scaling=Fit`
- `-AspectFill`

Para verificarlo:

```powershell
$out = New-TemporaryFile; $err = New-TemporaryFile
$p = Start-Process -FilePath "C:\Program Files\TigerVNC\vncviewer.exe" -ArgumentList "-FlagInvalido","100.100.166.120::5900" -RedirectStandardError $err.FullName -PassThru -Wait
Get-Content $err.FullName
```

## Pantalla negra en el viewer

Tres causas posibles:

### 1. DPMS off no esta activo

```bash
ssh jetson@<IP> "DISPLAY=:0 XAUTHORITY=/run/user/1000/gdm/Xauthority xset q | grep -A1 DPMS"
```

Debe decir `DPMS is Disabled`. Si esta `Enabled`, el autostart no se aplico. Verifica:

```bash
ssh jetson@<IP> "ls ~/.config/autostart/ && cat ~/.config/autostart/disable-screen-blanking.desktop"
```

Si falta, copialo desde `server/configs/disable-screen-blanking.desktop`.

Aplica en vivo (sin reboot):

```bash
ssh jetson@<IP> "DISPLAY=:0 XAUTHORITY=/run/user/1000/gdm/Xauthority bash -c 'xset s off; xset -dpms; xset s noblank'"
```

### 2. La sesion `:0` no esta corriendo

```bash
ssh jetson@<IP> "who; pgrep -u jetson Xorg"
```

Si no hay sesion, GDM autologin no esta funcionando. Verifica `/etc/gdm3/custom.conf` tiene `AutomaticLoginEnable=true` y `AutomaticLogin=jetson`.

### 3. x11vnc se conecto al display incorrecto

El service unit asume `-display :0` y `-auth /run/user/1000/gdm/Xauthority`. Si el UID es distinto (no 1000), edita el unit y reinicia.

## Resolucion 640x480 / desktop muy chico

**Esperado** cuando no hay monitor HDMI fisico conectado. El driver propietario NVIDIA Tegra rechaza activar el output sin hardware detectado, incluso con `CustomEDID` configurado.

**Workarounds:**

1. **Acepta el scaling del viewer** (default con `-FullScreen=1`). La imagen 640×480 se escala automaticamente a tu pantalla manteniendo aspect ratio 4:3.
2. **HDMI dummy plug fisico** (~5 USD). Pluggea un dummy en el puerto HDMI de la Jetson — el driver detecta "monitor conectado" via su EDID y sube a 1920×1080. Con `-RemoteResize=1` ya activo, el viewer ajusta solo.

**NO funciona** (probado, descartado):

- `Option "ConnectedMonitor" "HDMI-0"` en xorg.conf.
- `Option "CustomEDID" "HDMI-0:/path/edid.bin"` con un EDID binario falso.
- `Option "UseEDID" "false"`.
- `Option "ModeValidation" "AllowNonEdidModes, NoEdidMaxPClkCheck, ..."`.
- `xrandr --newmode + --addmode + --output`.

El driver Tegra L4T R32 ignora todo eso si no detecta HDMI fisico.

## "Unable to connect: connection refused"

```powershell
# 1. Verifica conectividad TCP/Tailscale desde Windows:
Test-NetConnection -ComputerName 100.100.166.120 -Port 5900
# TcpTestSucceeded debe ser True.
```

Si falla:

```powershell
# 2. ¿Tailscale autenticado y la Jetson visible?
& "C:\Program Files\Tailscale\tailscale.exe" status
# Debe listar jetson-nano con su IP 100.x.y.z.
```

Si la Jetson no aparece:

```bash
# 3. En la Jetson:
sudo tailscale status
# Si dice "Logged out", reautentica:
sudo tailscale up --ssh --hostname=jetson-nano
```

Si Tailscale OK pero el puerto 5900 no responde:

```bash
# 4. ¿x11vnc activo?
systemctl is-active x11vnc            # debe decir 'active'
sudo journalctl -u x11vnc -n 30 --no-pager
sudo ss -tlnp | grep :5900            # debe aparecer
```

## "Authentication failed" / pide password

El archivo binario `jetson-vnc.passwd` no coincide con `/etc/x11vnc.pass`. Regenera ambos:

```bash
# en la Jetson:
sudo rm /etc/x11vnc.pass
sudo VNC_PASSWORD='nuevopass' ./server/install-server.sh    # solo regenera lo faltante
sudo systemctl restart x11vnc.service
```

Y descarga la nueva copia al cliente Windows:

```powershell
scp jetson@100.100.166.120:/tmp/looker-passwd client\secrets\jetson-vnc.passwd
```

(Genera la copia con permisos abiertos primero: `sudo cp /etc/x11vnc.pass /tmp/looker-passwd && sudo chmod 644 /tmp/looker-passwd` y borrala despues.)

## Lag / latencia alta

```powershell
# Ver el path actual de Tailscale:
& "C:\Program Files\Tailscale\tailscale.exe" status | findstr "jetson-nano"
```

- `direct` (peer-to-peer UDP) -> latencia ~5-50 ms. Ideal.
- `relay "..."` (DERP relay) -> latencia 100-300+ ms. Significa que NAT traversal fallo.

Para forzar direct connection si DERP esta activo:

```bash
# en la Jetson, abre el puerto UDP que Tailscale negocia:
sudo tailscale ping <tu-otro-peer>
```

Si no hay manera de direct, considera:
- Cambiar de red Wi-Fi (algunas redes corporativas bloquean UDP arbitrario).
- Bajar la calidad del viewer en `Arguments` del shortcut: agrega `-CompressLevel=6 -QualityLevel=4`.

## Despues de boot, no puedo conectar

Espera 60-90 segundos. La cadena de boot:

1. Kernel + boot -> ~20s.
2. GDM3 levanta Xorg `:0`.
3. Autologin entra como `jetson`.
4. Unity se inicializa -> ~10-15s.
5. `x11vnc.service` arranca despues de `display-manager.service`.
6. `tailscaled` reconecta y se anuncia a la tailnet -> ~5-10s.

Total: ~60s tipicamente. Si tras 2 min sigue sin responder, conecta un monitor HDMI fisico para diagnosticar localmente.

## Tailscale dice "Logged out" en la Jetson

Por algun motivo (cambio de cuenta, expulsion manual, key expiry) la Jetson perdio su auth. Reautentica:

```bash
sudo tailscale up --reset --ssh --hostname=jetson-nano
```

Te imprime URL nueva. Sigue el flujo de login.

## Como pedir ayuda

Si nada de esto resuelve:

1. Abre un Issue con la plantilla "Bug report".
2. Incluye:
   - Salida de `tailscale status` en ambos lados.
   - Salida de `systemctl is-active tailscaled x11vnc` en la Jetson.
   - Ultimas 30 lineas de `journalctl -u x11vnc`.
   - Version de TigerVNC viewer y Tailscale Windows.
   - Que comando exacto fallo y que mensaje devolvio.
