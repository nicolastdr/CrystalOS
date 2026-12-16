# Crystal OS 0.4.1

Button-driven operating environment for CC:Tweaked.

## Install
Enable HTTP, then run:
`wget run https://raw.githubusercontent.com/nicolastdr/CrystalOS/main/installer.lua`

Choose CLIENT or SERVER.

## Upgrade and reinstall behavior
The installer detects an existing Crystal OS profile and displays its version. It rebuilds the managed code directories (`common`, `client`, `server`, `apps`) from the current manifest and always replaces `/startup.lua` with the selected role's current launcher. It preserves `client.dat`, `server.dat`, and `/CrystalOS/arquivos do usuario`. It also removes known obsolete legacy folders.

## Client
- Compact button-driven desktop.
- Computer screen or external CC:Tweaked monitor.
- User file manager restricted to `/CrystalOS/arquivos do usuario`.
- Create folders/files, browse folders, preview, edit, rename and delete user files.
- OS code and internal app catalog are not shown in the graphical file manager.

## Security note
The file manager restriction is a UI boundary, not a filesystem sandbox. A user with access to the raw CC:Tweaked shell can still access the filesystem. Authenticated remote server-side file editing is not included yet.

## Testing
This release has not yet been executed inside Minecraft. Test on a backup computer first, especially external monitor mode and installer upgrades.
