<#
.SYNOPSIS
    Looker - Cliente Windows installer. Instala TigerVNC + Tailscale, despliega
    el password VNC, y crea un acceso directo en el Desktop para conectar al
    host configurado en client/config/connection.json.

.DESCRIPTION
    Este script es idempotente: si ya esta todo instalado, sale sin romper nada.
    Requiere Windows 10+ con winget disponible. Puede pedir UAC durante los
    `winget install`.

.PARAMETER ConfigPath
    Ruta a un connection.json alternativo. Por defecto usa client/config/connection.json
    relativo al directorio del script.

.PARAMETER PasswordFilePath
    Ruta absoluta al archivo .passwd binario VNC. Por defecto usa el path resuelto
    desde connection.json.

.EXAMPLE
    .\install.ps1
    Ejecuta con la configuracion por defecto (apunta al Jetson del repo owner).

.EXAMPLE
    .\install.ps1 -ConfigPath C:\mi\otra\connection.json
    Usa una configuracion alternativa para conectar a otro host.

.NOTES
    Bajo el directorio del proyecto:
      client/lib/Logging.ps1     - logging helpers
      client/lib/Winget.ps1      - winget wrappers
      client/lib/Shortcut.ps1    - creacion del .lnk
      client/config/connection.json - configuracion del cliente
      client/secrets/*.passwd    - password binario VNC (NO commitear)
#>
[CmdletBinding()]
param(
    [string]$ConfigPath,
    [string]$PasswordFilePath
)

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
$repoRoot  = Split-Path -Parent $scriptDir

. (Join-Path $scriptDir "lib\Logging.ps1")
. (Join-Path $scriptDir "lib\Winget.ps1")
. (Join-Path $scriptDir "lib\Shortcut.ps1")

Write-Header "Looker - Remote Access Installer"

# ----- Step 0: load config -----
Write-Step "0/6" "Cargando configuracion..."
if (-not $ConfigPath) {
    $ConfigPath = Join-Path $scriptDir "config\connection.json"
}
if (-not (Test-Path $ConfigPath)) {
    Write-Fail "No se encuentra el archivo de configuracion: $ConfigPath"
    Write-Info "Copia client/config/connection.example.json a connection.json y editalo."
    exit 1
}
$config = Get-Content $ConfigPath -Raw | ConvertFrom-Json
Write-OK "config cargada desde $ConfigPath"
Write-Info "host=$($config.host)  port=$($config.port)  user=$($config.linuxUser)"

# ----- Step 1: prerequisites -----
Write-Step "1/6" "Verificando prerequisites..."
Assert-Winget | Out-Null

if (-not $PasswordFilePath) {
    $PasswordFilePath = Join-Path $repoRoot $config.viewer.passwordFile
}
if (-not (Test-Path $PasswordFilePath)) {
    Write-Fail "Falta archivo de password VNC: $PasswordFilePath"
    Write-Info "El password se genera en el servidor con 'x11vnc -storepasswd <password> <file>'."
    Write-Info "Copialo a $PasswordFilePath y vuelve a ejecutar."
    exit 1
}
Write-OK "password file presente: $PasswordFilePath"

# ----- Step 2: TigerVNC -----
Write-Step "2/6" "Instalando TigerVNC viewer..."
Install-WingetPackage -Id 'TigerVNC.TigerVNC' -DisplayName 'TigerVNC'

# ----- Step 3: Tailscale -----
Write-Step "3/6" "Instalando Tailscale..."
Install-WingetPackage -Id 'Tailscale.Tailscale' -DisplayName 'Tailscale'

# ----- Step 4: deploy password file to user's local secrets folder -----
Write-Step "4/6" "Verificando el archivo de password local..."
# El password file ya esta en client/secrets/ dentro del repo clonado.
# No movemos a %USERPROFILE%; usamos directamente la ubicacion del repo,
# asi el .lnk apunta a un path estable junto a su config.
Write-OK "usando in-place: $PasswordFilePath"

# ----- Step 5: find vncviewer.exe -----
Write-Step "5/6" "Buscando vncviewer.exe..."
$vncPath = Find-TigerVncViewer
Write-OK "vncviewer.exe -> $vncPath"

# ----- Step 6: create Desktop shortcut -----
Write-Step "6/6" "Creando acceso directo en el Desktop..."
$lnk = New-LookerShortcut `
    -ShortcutName $config.shortcutName `
    -VncViewerPath $vncPath `
    -PasswordFilePath $PasswordFilePath `
    -VncHost $config.host `
    -Port $config.port `
    -FullScreen $config.viewer.fullScreen `
    -RemoteResize $config.viewer.remoteResize
Write-OK "shortcut creado: $lnk"

# ----- Final notice -----
Write-Header "Instalacion completa"
Write-Host ""
Write-Host "ULTIMO PASO MANUAL (1 vez por equipo):" -ForegroundColor Yellow
Write-Host "  1. Click en el icono de Tailscale en la bandeja del sistema (junto al reloj)."
Write-Host "  2. Selecciona 'Log in' y autentica con la cuenta Tailscale del propietario."
Write-Host ""
Write-Host "Despues, doble click al shortcut '$($config.shortcutName)' del Desktop."
Write-Host "  - El viewer abre en pantalla completa con el escritorio remoto."
Write-Host "  - Presiona F8 para abrir el menu (Exit Full Screen, Disconnect, etc.)."
Write-Host ""
