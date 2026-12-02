# Changelog

Versions follow `v*.*.*` with dots. Dates are UTC. FormShot has not been released; these versions exist in the repository only.

## 0.1.0 · 2026-12-02

The family shell, with no renderer yet.

### Added

- The `./formshot` launcher for macOS and Linux and `formshot.bat` for Windows: install, boot, doctor, desktop builds and the rest, with `./formshot help` listing them.
- `./formshot doctor` checks the tools, the installs and the ports 5300, 5301 and 8300, one line each.
- `./build_app` builds the installable desktop app from start to finish.
- The FormShot service on 127.0.0.1:8300; it answers only this computer, and a change needs the FormShot window or your yes in it.
- Home: recent projects with previews, four starting templates (Empty studio, Product on white, Dark studio, Turntable), and a Trash you can restore from.
- Projects live in their own folder in `~/Documents/FormShot`.
- Open a project or a model with File > Open, or by dropping it on Home.
- The workspace: a viewport in the middle, a material library on the left (empty until materials arrive), an inspector on the right and a status bar.
- Menus, a command palette (Cmd or Ctrl+K) and keyboard shortcuts you can change.
- Items that are not built yet show in the menus greyed out, with a note saying they arrive in a later version.
- Preferences with General, Interface, Workspace, Keyboard Shortcuts, Rendering, Agent Programs and About pages.
- 29 themes and nine accent colours, applied before the first frame so the window never flashes.
- The interface is in English, with 25 more language tables in place for translation.
- The agent dock (Cmd or Ctrl+J): a shell, Chat, and tabs for Claude Code, Codex, Cursor and Antigravity when they are on your computer.
- Outside agents ask first: in Preferences you choose Ask, Allowed or Blocked.
- On macOS, the menus sit in the system menu bar; Preferences can bring them back into the window.
- The desktop shell with the Form family splash and the `.fshot` file association.
- The FormShot icon.
