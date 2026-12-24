# Crystal OS 0.9.38

CC:Tweaked operating system with a server-authoritative virtual economy and player marketplace.

## Install

Enable HTTP in CC:Tweaked, then run:

```lua
wget run https://raw.githubusercontent.com/nicolastdr/CrystalOS/main/installer.lua
```

Choose CLIENT, SERVER, MOBILE, or SCREEN MODE.

## Crystal Economy

- The server stores every player's wallet balance in its private server database.
- Only the server administrator can grant, remove, or set player balances.
- Physical cash deposits are entered by the administrator only after receiving the cash and securing it in a reserved, locked chest.
- Cash withdrawals reduce both the player's wallet and the recorded physical vault reserve.
- The server records the deposit in its vault ledger and credits the selected player's wallet.
- The virtual wallet is independent of Lightman's Currency and does not require its ATM, Trading Terminal, or ComputerCraft integration.

## Crystal Market

- Players can publish products with a title, description, price, and quantity.
- Buyers pay from their server wallet.
- Payment is transferred to the seller's wallet by the server.
- The seller and buyer arrange physical item delivery in Minecraft; the Market records the payment and stock, but does not move Minecraft items automatically.
- Players can remove their own listings.
- Screen Mode includes the same Market and wallet experience in Workspace.

## Server administration

Open ECONOMY on the SERVER computer to manage wallets. Cash deposit should only be used after the administrator has physically secured the corresponding money in the private vault chest. GRANT MONEY is for server-issued virtual funds and does not increase the physical vault record.

## App Store

- The server hosts Lua apps in `/CrystalOS/app_repository`.
- Authorized clients can browse the server catalog and install apps using their special app disks.
- Installed apps are stored in `/CrystalOS/installed_apps`.

## Data

Wallets, listings, transaction history, and vault records are saved in `/CrystalOS/server.dat` on the server computer. Client computers cannot directly edit this database.

## Crystal Social

Crystal Social is available in CLIENT, SCREEN MODE, and MOBILE. Posts are stored on the server and synchronized to authorized devices. Players can publish text, choose preset illustrations, and like or delete their own posts. Mobile mode includes a touch pixel-art canvas; CLIENT and SCREEN MODE use preset illustrations only. The SERVER mode hosts the social feed service and does not show the social app interface.
