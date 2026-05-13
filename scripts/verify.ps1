<#
.SYNOPSIS
    Looker - verificacion end-to-end del cliente Windows.
    Comprueba prerequisites, archivos y conectividad sin tocar la instalacion.

.EXAMPLE
    .\scripts\verify.ps1
#>
[CmdletBinding()]
param()

$ErrorActionPreference = "Continue"
$repoRoot = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Definition)

. (Join-Path $repoRoot "client\lib\Logging.ps1")

Write-Header "Looker - Verification"

$failed = 0
function Check {
    param([string]$Name, [scriptblock]$Test)
    Write-Host -NoNewline ("  {0,-50}" -f $Name)
    try {
        if (& $Test) {
            Write-Host "[OK]" -ForegroundColor Green
        } else {
            Write-Host "[FAIL]" -ForegroundColor Red
            $script:failed++
        }
    } catch {
        Write-Host "[ERROR] $_" -ForegroundColor Red
        $script:failed++
    }
}

Check "winget disponible"                { $null -ne (Get-Command winget.exe -ErrorAction SilentlyContinue) }
Check "TigerVNC viewer instalado"        { Test-Path "C:\Program Files\TigerVNC\vncviewer.exe" }
Check "Tailscale Windows instalado"      { Test-Path "C:\Program Files\Tailscale\tailscale.exe" }
Check "connection.json existe"           { Test-Path (Join-Path $repoRoot "client\config\connection.json") }
Check "password file existe"             {
    $cfg = Get-Content (Join-Path $repoRoot "client\config\connection.json") -Raw | ConvertFrom-Json
    Test-Path (Join-Path $repoRoot $cfg.viewer.passwordFile)
}
Check "shortcut en Desktop"              {
    $cfg = Get-Content (Join-Path $repoRoot "client\config\connection.json") -Raw | ConvertFrom-Json
    Test-Path (Join-Path ([Environment]::GetFolderPath('Desktop')) ($cfg.shortcutName + ".lnk"))
}
Check "Tailscale autenticado"            {
    $status = & "C:\Program Files\Tailscale\tailscale.exe" status 2>&1 | Out-String
    $status -notmatch "Logged out"
}
Check "host VNC alcanzable"              {
    $cfg = Get-Content (Join-Path $repoRoot "client\config\connection.json") -Raw | ConvertFrom-Json
    (Test-NetConnection -ComputerName $cfg.host -Port $cfg.port -InformationLevel Quiet -WarningAction SilentlyContinue)
}

Write-Host ""
if ($failed -eq 0) {
    Write-Host "All checks passed." -ForegroundColor Green
    exit 0
} else {
    Write-Host "$failed check(s) failed. Revisa README.md / docs/troubleshooting.md." -ForegroundColor Red
    exit 1
}
