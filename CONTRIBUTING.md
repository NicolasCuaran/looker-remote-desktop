# Contribuir a Looker

Gracias por interesarte en contribuir. Este documento explica como aportar codigo, documentacion o reportes.

## Tipos de contribucion

- **Reportar bugs** -> [Issue tracker](../../issues) con la plantilla "Bug report".
- **Sugerir features** -> Issue con la plantilla "Feature request".
- **Pull Request** -> ver el flujo abajo.

## Flujo de trabajo de PR

1. Hacer fork del repo y crear una branch desde `main`:
   ```bash
   git checkout -b feat/mi-cambio
   ```
2. Mantener la branch enfocada en un solo tema. PRs gigantes son dificiles de revisar.
3. Antes de hacer commit corre el linter localmente:
   - **Shell:** `shellcheck server/**/*.sh`
   - **PowerShell:** `Invoke-ScriptAnalyzer -Path client/ -Recurse`
4. Mensajes de commit en presente / imperativo:
   - Bueno: `add support for IPv6 Tailscale hosts`
   - Malo: `added stuff`, `fix bug`
5. **NO incluir secrets** en el commit. El `.gitignore` cubre lo conocido, pero antes de pushear verifica:
   ```bash
   git diff --cached | grep -iE 'password|secret|api[_-]?key|token'
   ```
6. Abrir el PR usando la plantilla `.github/PULL_REQUEST_TEMPLATE.md`. Marcar todos los checkboxes aplicables.

## Estilo de codigo

### PowerShell (client/)
- Funciones en `PascalCase` con prefijo verb-noun (`New-LookerShortcut`, `Get-TigerVncViewer`).
- Variables locales en `camelCase`.
- Comentarios en espanol o ingles, consistentes dentro de un archivo.
- Cero emojis en codigo.
- Bloques `[CmdletBinding()]` y comentarios `<#...#>` para funciones publicas.

### Shell (server/)
- `set -euo pipefail` siempre.
- Usar las funciones de `server/lib/utils.sh` (`log_step`, `log_ok`, `ensure_pkg`, etc.) en lugar de `echo` crudo.
- Idempotencia obligatoria: el script debe poder correrse 2 veces sin daño.
- Variables locales con `local`.
- Comprobar `command -v` antes de asumir que un binario existe.

### Markdown
- H1 (#) solo para el titulo del documento.
- Codeblocks siempre con lenguaje declarado (` ```bash ` no ` ``` `).
- Tablas para comparaciones, listas para pasos.

## Probar tus cambios

### Probar el cliente (sin tocar Jetson real)
1. Editar `client/config/connection.json` apuntando a un host que no exista (e.g. `127.0.0.1` o un VNC test server).
2. Ejecutar `.\client\install.ps1`.
3. Verificar:
   - winget instala TigerVNC y Tailscale.
   - El shortcut "Jetson Nano.lnk" aparece en tu Desktop con los args correctos.
   - El shortcut puede lanzar `vncviewer` sin error (aunque la conexion al host fake falle, el viewer arranca).

### Probar el servidor (necesita Jetson o VM Ubuntu 18.04)
1. Clonar el repo en la Jetson.
2. `sudo VNC_PASSWORD=test1234 ./server/install-server.sh`.
3. Verificar:
   - `systemctl is-active x11vnc tailscaled` -> ambos `active`.
   - `ss -tlnp | grep 5900` muestra x11vnc escuchando.
   - El autostart file existe en `~/.config/autostart/`.
4. Probar el rollback: `sudo ./server/uninstall-server.sh`.

## Reportar problemas de seguridad

Si encuentras un problema de seguridad **NO** lo abras como issue publico. Manda detalle al maintainer (ver `README.md` -> Contacto).

## Licencia

Al contribuir aceptas que tu codigo se publique bajo la licencia [MIT](LICENSE) del proyecto.
