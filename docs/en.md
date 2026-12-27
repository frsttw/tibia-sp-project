# FRSTT Edition guide

## Before installing

Use 64-bit Windows 10 or 11 with .NET Framework 4.8, [OTClient 4.2](https://github.com/opentibiabr/otclient/releases/tag/4.2), and [Canary 3.6.1](https://github.com/opentibiabr/canary/releases/tag/v3.6.1). The client needs unpacked module folders, and the server must already run a playable local world. Use a world, client files, and other compatible resources you are entitled to use.

The client folder contains `init.lua` and `modules`. The server folder contains `canary.exe`, `config.lua`, and `data/scripts`. Keep these settings in `config.lua`:

```lua
ip = "127.0.0.1"
bindOnlyGlobalAddress = true
```

Check that your login service and database also use the loopback address. Your base configuration controls world settings such as experience rates and combat rules.

## Play and update

1. Close the client and server. Run the installer and choose both folders.
2. Click **Check folders**. If the installer finds an incompatible file, use a clean copy of OTClient 4.2 in a separate folder.
3. Click **Install edition** and start your base as usual. Client features become available when you enter a local world running the server add-on.
4. To update, use **Remove edition** in the installer for your current version, then run the new version. Keep each installer with its SHA-256 file.

Verify the executable in PowerShell and compare the result with the release’s `.sha256` file.

```powershell
Get-FileHash -Algorithm SHA256 -LiteralPath '.\Tibia-SP-FRSTT-Edition-Setup.exe'
```

## Experience, travel and purchases

The bar above the character shows progress through the level and animates experience gains. In a world running the edition, open **Travel** on the map to search destinations. The Hunts list shows destinations whose minimum level your character has reached. Travel requires a protection zone and no combat lock.

Respawning uses the last town recorded near a temple in a protection zone. Traveling to an allowed town also updates that record.

The administrator can create `data/frstt_sp_travel.lua` in the Canary folder and restart the server. Without this file, direct destinations start empty. Choose only towns and points that your world allows players to access. The server checks destinations and levels.

```lua
return {
    towns = {1, 2}, -- Town IDs in your world
    hunts = {
        -- Example format. Replace with coordinates from your map.
        -- {name = "Hunting area", level = 20, position = {x = 1000, y = 1000, z = 7}},
    },
}
```

In **Inbox**, open the Store backpack and drag an item to your main backpack or an open bag you own. Transfers respect item restrictions and bag capacity.

## Houses and rewards

The housing directory reads properties from your installed world. Standard Canary uses its native acquisition process. Instant purchase from the directory requires a base that provides `House:tryLocalPurchase`. Returning to a house you own respects combat locks.

The calendar follows your server’s local date. Type `!daily` to view the reward. Claiming depends on free space and on the items available in your base catalog.

## Simulated characters

Residents spawn in the towns on your map. Where there is a walkable path to a nearby hunting area on the same floor, some residents buy supplies, head out hunting, and bring loot back. They only collect from kills without player participation. Use `!residents` to view simulated characters’ levels, experience, and wins. Their progress and supplies stay in the world’s database.

When the world starts, the server creates **FRSTT Market**, a service character with login blocked. If that name is taken, it chooses another service name. The residents’ offers appear on the native Market and you can buy them with your own character.

To customize the behavior, create `data/frstt_sp_residents.lua` in the Canary folder and restart the server. Set `marketMerchant = ""` to turn off resident offers. An installation that already has a dedicated merchant can keep that character’s exact name in `marketMerchant`.

```lua
return {
    marketMerchant = "@automatic",
    maxResidents = 120,
}
```

Residents store their loot and list some of the tradeable items on the Market. Use `marketPrices` with item IDs and prices to set values or enable other tradeable items from your base. Stackable items that Canary supports for stowing may receive a default price.

The same file supports `residentsPerDistrict`, `huntRadius`, `discoverHunts`, and `duels`. Duels are initially off and respect world type and protected areas. Set `enabled = false` to pause the simulation. For custom worlds, `landmarks` accepts points by town ID. Each entry in `expeditions` takes a `town` ID, a `tier` from 1 to 4, and lists called `outbound`, `inbound`, and `depot` with `{x, y, z}` points from your map. The first outbound point serves as the supply stop. Routes that change floors need the entry and landing points of each stair.

Use `hunts` and `explorers` to mark additional hunting and exploration areas. Each entry uses `{x, y, z, tier}`, with tiers from 1 to 4. Your local settings file stays in place across updates.

## Recovery and removal

The installer saves originals in `.frstt-edition` inside the client folder. To restore them, shut down the world, open the same installer, choose the same folders, and select **Remove edition**. Your base retains its database, characters, and configuration.

If setup is interrupted, close the client and server and run the same installer again with the same folders. If the installer reports a conflict with a manually edited file, back up the edit before restoring the installed or original version of that file.

[Back to the project](../README.md)
