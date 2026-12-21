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

## Houses and rewards

The housing directory reads properties from your installed world. Standard Canary uses its native acquisition process. Instant purchase from the directory requires a base that provides `House:tryLocalPurchase`. Returning to a house you own respects combat locks.

The calendar follows your server’s local date. Type `!daily` to view the reward. Claiming depends on free space and on the items available in your base catalog.

## Recovery and removal

The installer saves originals in `.frstt-edition` inside the client folder. To restore them, shut down the world, open the same installer, choose the same folders, and select **Remove edition**. Your base retains its database, characters, and configuration.

If setup is interrupted, close the client and server and run the same installer again with the same folders. If the installer reports a conflict with a manually edited file, back up the edit before restoring the installed or original version of that file.

[Back to the project](../README.md)
