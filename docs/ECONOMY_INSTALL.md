# Crystal OS 0.9.34 - Installation

## Minecraft requirements

Install the following mods on BOTH the client and the dedicated server:
- CC:Tweaked for Minecraft 1.21.1 / NeoForge.
- Lightman's Currency for Minecraft 1.21.1 / NeoForge.

The 1.21.1 NeoForge line of Lightman's Currency includes its ComputerCraft integration. The integration exposes:
- `lc_atm`: account lookup and balance reading.
- `lc_terminal`: network trader discovery and offer management.
- Trader child peripherals such as item-trade methods.
- The `lc_money` Lua API for money-value calculations.

Do not install CCLC just for this build. It is a separate Trade Link addon and is not the integration used by this version of Crystal OS.

## Crystal OS system installation

1. Put a CC:Tweaked computer in the world.
2. Enable HTTP in the CC:Tweaked config.
3. Run:
   `wget run https://raw.githubusercontent.com/nicolastdr/CrystalOS/main/installer.lua`
4. Choose the required role:
   - CLIENT: player computer with desktop and Market.
   - SERVER: central Crystal OS administration computer.
   - BANK: dedicated Crystal Bank terminal.
   - MOBILE: pocket computer.
   - SCREEN MODE: monitor-based desktop.

For updates, run the same installer again and choose the existing role, or use:
`wget run https://raw.githubusercontent.com/nicolastdr/CrystalOS/main/installer.lua -- --update`

## Connecting Lightman's Currency

- For Market, connect a Lightman's Currency Trading Terminal to the computer using a wired modem/network. Add your shop/trading machines to the Lightman's Currency network and grant the computer permission to view/edit trades.
- For Bank Mode, connect a Lightman's Currency ATM block as a peripheral using a wired modem.
- The Crystal Bank currently reads account names and balances through the documented `lc_atm` peripheral. Deposits and withdrawals still use Lightman's Currency's own ATM interface because its CC peripheral does not expose direct deposit/withdraw methods.
- The Market edits existing item-trade slots on networked traders. Create the trader and at least one trade slot in Lightman's Currency first; then use Market to set the item, amount, SALE direction, and LC money-value price.

## Price format

The Lightman's Currency money parser accepts money-value strings. Example:
`coin;1-lightmanscurrency:coin_copper`

The exact money type and item identifier must exist in the installed Lightman's Currency version.
