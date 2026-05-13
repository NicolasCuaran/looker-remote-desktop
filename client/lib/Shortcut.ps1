# Looker - Windows shortcut (.lnk) helper.
# Requires Logging.ps1 to be sourced first.

function Find-TigerVncViewer {
    $candidates = @(
        "C:\Program Files\TigerVNC\vncviewer.exe",
        "C:\Program Files (x86)\TigerVNC\vncviewer.exe",
        "${env:LocalAppData}\Programs\TigerVNC\vncviewer.exe"
    ) | Where-Object { Test-Path $_ }

    if ($candidates) {
        return $candidates[0]
    }

    Write-Info "no encontrado en rutas estandar, escaneando Program Files..."
    $found = Get-ChildItem -Path 'C:\Program Files','C:\Program Files (x86)' `
        -Recurse -Filter 'vncviewer.exe' -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if ($found) { return $found.FullName }

    throw "vncviewer.exe no encontrado. La instalacion de TigerVNC no completo correctamente."
}

function New-LookerShortcut {
    <#
    .SYNOPSIS
        Crea o sobrescribe el shortcut .lnk en el Desktop apuntando al TigerVNC viewer
        con los argumentos correctos para conectar al host configurado.

    .PARAMETER ShortcutName
        Nombre del archivo (sin extension). El .lnk se crea en el Desktop del usuario.

    .PARAMETER VncViewerPath
        Ruta absoluta a vncviewer.exe.

    .PARAMETER PasswordFilePath
        Ruta absoluta al archivo binario de password VNC (formato TigerVNC).

    .PARAMETER VncHost
        IP o hostname del servidor VNC (la Jetson).

    .PARAMETER Port
        Puerto VNC (default 5900).

    .PARAMETER FullScreen
        Abrir en pantalla completa (recomendado por el scaling automatico).

    .PARAMETER RemoteResize
        Ajustar viewer si el server cambia de resolucion (util si en el futuro
        se conecta un HDMI dummy plug al Jetson).
    #>
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Low')]
    param(
        [Parameter(Mandatory)][string]$ShortcutName,
        [Parameter(Mandatory)][string]$VncViewerPath,
        [Parameter(Mandatory)][string]$PasswordFilePath,
        [Parameter(Mandatory)][string]$VncHost,
        [int]$Port = 5900,
        [bool]$FullScreen = $true,
        [bool]$RemoteResize = $true
    )

    $desktop = [Environment]::GetFolderPath('Desktop')
    $lnkPath = Join-Path $desktop ($ShortcutName + ".lnk")

    $argsList = @(
        '-PasswordFile="' + $PasswordFilePath + '"'
    )
    if ($FullScreen)   { $argsList += '-FullScreen=1' }
    if ($RemoteResize) { $argsList += '-RemoteResize=1' }
    $argsList += "$($VncHost)::$($Port)"

    if (-not $PSCmdlet.ShouldProcess($lnkPath, 'Create or overwrite Desktop shortcut')) {
        return $lnkPath
    }

    $ws  = New-Object -ComObject WScript.Shell
    $lnk = $ws.CreateShortcut($lnkPath)
    $lnk.TargetPath       = $VncViewerPath
    $lnk.Arguments        = ($argsList -join ' ')
    $lnk.WorkingDirectory = Split-Path -Parent $VncViewerPath
    $lnk.IconLocation     = $VncViewerPath + ',0'
    $lnk.Description      = "Looker - acceso remoto a $VncHost via Tailscale (TigerVNC)"
    $lnk.WindowStyle      = 1
    $lnk.Save()

    return $lnkPath
}
