# Looker - Cliente Windows

PowerShell installer para Windows 10/11 que configura el lado cliente de Looker.

## Uso

```powershell
.\install.ps1
```

Ver [`docs/client-setup.md`](../docs/client-setup.md) para detalles paso a paso.

## Estructura

```
client/
├── install.ps1               Installer principal
├── uninstall.ps1             Rollback
├── config/
│   ├── connection.json       Configuracion local (gitignored)
│   └── connection.example.json   Template
├── lib/
│   ├── Logging.ps1           Helpers de logging (Write-Step, Write-OK, etc.)
│   ├── Winget.ps1            Wrappers idempotentes de winget
│   └── Shortcut.ps1          Creacion del .lnk con New-LookerShortcut
└── secrets/
    └── jetson-vnc.passwd     Password binario VNC (gitignored)
```

## Configuracion

Edita `config/connection.json`:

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

| Campo | Descripcion |
|---|---|
| `host` | IP Tailscale (`100.x.y.z`) o hostname (`jetson-nano`) del servidor |
| `port` | Puerto VNC, default 5900 |
| `linuxUser` | Usuario que corre la sesion `:0` en la Jetson (informativo) |
| `shortcutName` | Nombre del `.lnk` que se crea en el Desktop |
| `viewer.fullScreen` | Si `true`, agrega `-FullScreen=1` a los args del viewer |
| `viewer.remoteResize` | Si `true`, agrega `-RemoteResize=1` |
| `viewer.passwordFile` | Ruta relativa al repo del archivo binario VNC |

## Multiples hosts

Crea un `connection-<nombre>.json` por host y ejecuta:

```powershell
.\install.ps1 -ConfigPath config\connection-jetson-A.json
.\install.ps1 -ConfigPath config\connection-jetson-B.json
```

Cada uno crea un shortcut diferente (si los `shortcutName` son distintos).
