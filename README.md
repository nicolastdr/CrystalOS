# Crystal OS 0.9.34

Button-driven CC:Tweaked operating environment with server-hosted Lua apps and Lightman's Currency integration.

## Install

Enable HTTP in CC:Tweaked, then run:

```lua
wget run https://raw.githubusercontent.com/nicolastdr/CrystalOS/main/installer.lua
```

Choose CLIENT, SERVER, BANK, MOBILE, or SCREEN MODE.

Detailed Minecraft mod and client installation instructions: [docs/ECONOMY_INSTALL.md](docs/ECONOMY_INSTALL.md).

## Economy

- Crystal Market discovers real Lightman's Currency network traders through the `lc_terminal` ComputerCraft peripheral.
- Market can inspect offers and edit existing item-trade slots when the computer has permission.
- Crystal Bank reads account names and balances from the `lc_atm` peripheral.
- The Lightman's Currency mod remains authoritative for money and actual purchases.
- Deposits and withdrawals still use Lightman's Currency's ATM interface; the documented CC ATM peripheral does not expose direct deposit/withdraw calls.

## App Store

- The server hosts Lua apps in `/CrystalOS/app_repository`.
- Authorized clients can browse the server catalog and install apps using their special app disks.
- Installed apps are stored in `/CrystalOS/installed_apps`.

## Notes

This release is an initial economy integration. Test the Market with a non-critical trader and a backup world first. The exact methods available depend on the installed Lightman's Currency version and the permissions granted to the connected computer.
