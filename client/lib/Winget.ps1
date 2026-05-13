# Looker - winget helpers.
# Requires Logging.ps1 to be sourced first.

function Assert-Winget {
    $cmd = Get-Command winget.exe -ErrorAction SilentlyContinue
    if (-not $cmd) {
        Write-Fail "winget no esta disponible."
        Write-Fail "Instala 'App Installer' desde Microsoft Store y vuelve a ejecutar."
        throw "winget missing"
    }
    Write-OK "winget detectado: $($cmd.Source)"
    return $cmd
}

function Install-WingetPackage {
    param(
        [Parameter(Mandatory)][string]$Id,
        [string]$DisplayName = $Id
    )
    Write-Info "winget install $Id ..."
    winget install --id $Id -e --silent --accept-source-agreements --accept-package-agreements
    # -1978335189 = APPINSTALLER_CLI_ERROR_NO_APPLICABLE_UPDATE_FOUND (ya instalado, idempotente)
    if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne -1978335189) {
        Write-Warn "winget devolvio codigo $LASTEXITCODE para $DisplayName. Verificando si quedo instalado..."
        winget list --id $Id -e | Out-Null
        if ($LASTEXITCODE -ne 0) {
            throw "Fallo la instalacion de $DisplayName via winget."
        }
    }
    Write-OK "$DisplayName instalado (o ya presente)"
}
