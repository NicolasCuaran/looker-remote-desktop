---
name: Bug report
about: Reportar un problema reproducible en el cliente o el servidor
title: '[BUG] '
labels: bug
---

## Descripcion
Que pasa y que esperabas que pasara.

## Pasos para reproducir
1. ...
2. ...
3. ...

## Entorno

**Cliente:**
- Sistema operativo y version:
- Version de TigerVNC viewer: `vncviewer.exe --version`
- Version de Tailscale: (system tray -> About)

**Servidor:**
- Modelo (Jetson Nano / etc):
- JetPack / L4T version: `cat /etc/nv_tegra_release`
- `uname -a`:
- `tailscale version`:
- `systemctl is-active x11vnc tailscaled`:

## Logs relevantes

```
(pega salida de journalctl -u x11vnc -n 50 si aplica)
```

## Notas adicionales
