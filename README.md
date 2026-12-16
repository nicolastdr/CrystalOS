# Crystal OS 0.5.0

Button-driven CC:Tweaked operating environment with a server-hosted Lua app library.

## Install
Enable HTTP, then run:
`wget run https://raw.githubusercontent.com/nicolastdr/CrystalOS/main/installer.lua`

Choose CLIENT or SERVER.

## App Store
- The server has an App Store administration screen.
- Server administrators can create an app, edit its Lua source, and host it in `/CrystalOS/app_repository`.
- Authorized clients can browse the server catalog and install apps.
- Installed client apps are stored in `/CrystalOS/installed_apps`.
- After installation, the client offers OPEN APP and ADD TO HOME.
- The home screen supports up to three custom app shortcuts. Adding a fourth asks which shortcut to replace; it does not uninstall the replaced app.
- The APP DRAWER lists installed apps, including apps not pinned to the home screen.

## Lua app API v1
An app must return a function that receives `crystal`. It can use:
- `crystal.ui.frame(title, subtitle)`
- `crystal.ui.label(x, y, text, color)`
- `crystal.ui.button(x, y, width, label, action, color, height)`
- `crystal.ui.click(buttons)`
- `crystal.ui.ask(prompt, default)`
- `crystal.colors`

The app runtime exposes a restricted Lua environment and does not expose filesystem, shell, rednet, or operating-system APIs to third-party app code.

## Notes
- Apps are hosted on the server and transferred to clients over Rednet.
- Package source is limited to 48 KB.
- Client must be authorized, have positive credits, and have an active server connection to browse/install.
- App editor uses the built-in CC:Tweaked Lua editor; typing is expected when writing source code.
- This version has not yet been tested in Minecraft. Test on a backup client and server first.
