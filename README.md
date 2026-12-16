# Crystal OS 0.3.0

Crystal OS is being rebuilt as a button-driven operating environment for CC:Tweaked.

## Install
With HTTP enabled:
`wget run https://raw.githubusercontent.com/nicolastdr/CrystalOS/main/installer.lua`

Choose CLIENT or SERVER in the installer.

## Client desktop
- Compact UI with small controls and lightweight screen transition.
- Built-in app launcher on the desktop.
- Local computer terminal or external CC:Tweaked monitor display.
- File manager restricted to `/CrystalOS/arquivos do usuario`.
- Internal app registry stored in `/CrystalOS/apps`.
- System startup, profile and client data are not shown in the graphical file manager.

## Server
The server remains a separate administration program, not a client desktop.

## Important limitations
The file manager restriction is a graphical access restriction, not an operating-system security sandbox: a user who opens the raw CC:Tweaked shell can still use filesystem commands. A privileged, authenticated server-to-client remote file manager is not implemented in this release yet. It must be added with an explicit admin authentication protocol before remote editing is safe.

The external monitor mode and user-file manager need in-game CC:Tweaked testing on both computer terminals and monitors. GitHub Actions is also running syntax checks for this release.
