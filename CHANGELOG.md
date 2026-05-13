# Changelog

Todos los cambios notables del proyecto se documentan en este archivo.

El formato sigue [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) y este proyecto adhiere a [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.0.0] - 2026-05-13

### Added
- Estructura inicial del repositorio con separacion `client/` (Windows) y `server/` (Jetson Nano).
- Cliente Windows: `client/install.ps1` modular que instala TigerVNC viewer + Tailscale via winget, despliega el password VNC y crea el shortcut en el Desktop. Modulos reusables en `client/lib/`.
- Servidor: `server/install-server.sh` idempotente que configura `x11vnc`, `tailscale`, GDM3 autologin y autostart de DPMS off en una Jetson Nano JetPack 4.6.
- Scripts de rollback: `client/uninstall.ps1` y `server/uninstall-server.sh`.
- Documentacion en `docs/`: arquitectura, server setup, client setup, troubleshooting, security, FAQ.
- CI: PSScriptAnalyzer + ShellCheck + markdownlint via GitHub Actions.
- Templates de Issues y PR.
- `.gitignore` que excluye secrets (`*.passwd`, `connection.json` con datos del owner).

### Architecture notes
- Comunicacion sobre Tailscale (WireGuard) — sin port-forwarding de router.
- VNC server (`x11vnc`) comparte la sesion X `:0` existente (no Xvnc dedicado).
- Cliente usa `-FullScreen=1` + `-RemoteResize=1` (escalado automatico de la imagen 640x480 del Jetson hasta el tamano de la pantalla del cliente, manteniendo aspect ratio).

[Unreleased]: https://github.com/OWNER/looker-remote-desktop/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/OWNER/looker-remote-desktop/releases/tag/v1.0.0
