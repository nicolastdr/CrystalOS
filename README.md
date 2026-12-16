# Crystal OS 0.4.2

Button-driven operating environment for CC:Tweaked.

## Install
Enable HTTP, then run:
`wget run https://raw.githubusercontent.com/nicolastdr/CrystalOS/main/installer.lua`

Choose CLIENT or SERVER.

## Upgrade and reinstall behavior
The installer detects an existing Crystal OS profile, shows its version, rebuilds managed code directories from the current manifest, and always replaces `/startup.lua`. It preserves `client.dat`, `server.dat`, and `/CrystalOS/arquivos do usuario`.

## Client reliability
- Missing legacy display settings are repaired with a safe default.
- The client sends a server heartbeat every two seconds.
- Missing server heartbeat for more than six seconds blocks client button interactions.
- Removing the modem blocks access immediately; reconnecting requires a fresh server status.
- The server remains authoritative for authorization and credits.

## Important limitations
The lockout is enforced by the Crystal OS client interface. It is not a tamper-proof security sandbox against a player with access to the raw CC:Tweaked shell or direct filesystem access. External monitor behavior and live disconnect handling still require in-game testing.

## Test
Install first on a disposable test computer or after backing up the existing world and personal files. Test server shutdown, modem removal, modem reconnection, and a client with an old profile missing the display setting.
