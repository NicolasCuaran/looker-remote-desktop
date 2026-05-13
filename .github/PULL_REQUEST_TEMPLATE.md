## Resumen
Que cambia este PR y por que.

## Tipo de cambio
- [ ] Bug fix
- [ ] Nueva funcionalidad
- [ ] Refactor sin cambio de comportamiento
- [ ] Documentacion
- [ ] CI / infra
- [ ] Otro:

## Como se probo
- [ ] `client/install.ps1` corre sin errores en Windows 10/11.
- [ ] `server/install-server.sh` corre sin errores en una Jetson Nano (o entorno equivalente).
- [ ] Shortcut del Desktop conecta correctamente despues del install.
- [ ] Documentacion actualizada (README / docs/).

## Checklist
- [ ] `shellcheck` pasa en cambios a `*.sh`.
- [ ] `PSScriptAnalyzer` pasa en cambios a `*.ps1`.
- [ ] No se agregaron secrets al repo (passwords, tokens, llaves privadas, archivos `.passwd` o `.env`).
- [ ] `.gitignore` cubre los nuevos archivos sensibles si los hay.
