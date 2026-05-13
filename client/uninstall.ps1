<#
.SYNOPSIS
    Looker - Remueve el shortcut del Desktop y opcionalmente desinstala TigerVNC + Tailscale.

.PARAMETER RemovePackages
    Si se especifica, tambien desinstala TigerVNC y Tailscale via winget.
    Por defecto solo borra el shortcut y deja los binarios (los reuses para otros setups).
#>
[CmdletBinding()]
param(
    [switch]$RemovePackages
)

$ErrorActionPreference = "Stop"
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
. (Join-Path $scriptDir "lib\Logging.ps1")

Write-Header "Looker - Uninstaller"

# Load connection.json to know the shortcut name
$configPath = Join-Path $scriptDir "config\connection.json"
$shortcutName = "Jetson Nano"
if (Test-Path $configPath) {
    $cfg = Get-Content $configPath -Raw | ConvertFrom-Json
    if ($cfg.shortcutName) { $shortcutName = $cfg.shortcutName }
}

$desktop = [Environment]::GetFolderPath('Desktop')
$lnk = Join-Path $desktop ($shortcutName + ".lnk")
if (Test-Path $lnk) {
    Remove-Item $lnk -Force
    Write-OK "shortcut removido: $lnk"
} else {
    Write-Info "no habia shortcut en $lnk"
}

if ($RemovePackages) {
    Write-Step "1/2" "Desinstalando TigerVNC..."
    winget uninstall --id TigerVNC.TigerVNC -e --silent
    Write-Step "2/2" "Desinstalando Tailscale..."
    winget uninstall --id Tailscale.Tailscale -e --silent
    Write-OK "packages desinstalados"
} else {
    Write-Info "TigerVNC y Tailscale NO desinstalados. Usa -RemovePackages para hacerlo."
}

Write-Host ""
Write-Host "Limpieza completa." -ForegroundColor Green
