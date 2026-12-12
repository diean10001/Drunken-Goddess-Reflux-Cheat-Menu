# Drunken Goddess Reflux — F1 Cheat Menu Mod

**English** | [简体中文](README_CN.md)

A lightweight, bilingual (**English / Chinese**) in-game cheat menu and one-click GUI installer for **Drunken Goddess Reflux** (*《酒鬼女神的酒诡》*, Unreal Engine 5.8).

## Features (Press `F1` in-game to toggle)

The menu auto-detects the game language (English / Chinese) and includes a one-click **`EN` / `中文`** toggle in the header.

- **Anti-Vomit Lock (Toggle)**: Your alcohol still rises normally so you can play high-cost trick cards, but it is capped at your max limit so you never vomit/bust.
- **Glass X-Ray (Toggle)**: Displays a real-time floating overlay above every cup on the table showing its true alcohol degree (including multipliers and drink name). Stays visible even when the menu is hidden with `F1`.
- **Add Opponent Alcohol**: Three independent buttons (**`+5`**, **`+10`**, **`+30`**) to add alcohol directly to Fam.
- **Instant Drunk Opponent**:
  - **Normal Win**: Sets Fam just above her max limit (and clamps her drink so she won't accidentally spill into Overkill) — cheer to win normally.
  - **Overkill**: Pushes Fam far past the Overkill margin — cheer to trigger Overkill.
- **Add Coins**: Independent **`+100`**, **`+500`**, **`+1000`** buttons (works both during matches and in bar exploration mode).
- **Card Spawner**: Browse and spawn any trick card or special card (Devil Liver / Wasted) directly into your hand.

## Download & Installation

Download the latest release from the **[Releases](../../releases)** page:

- **Single-File Installer (Recommended)**: `PukeyCheatMenu_Setup.exe` — double-click to run directly.
  > Note: Because the executable is unsigned, Windows SmartScreen may show a warning ("Windows protected your PC"). Click **More info → Run anyway** to proceed, or use the Portable ZIP below to inspect all scripts before running.
- **Portable ZIP**: `PukeyCheatMenu_Portable.zip` — extract the entire archive, then double-click `Install_or_Uninstall.bat`.

### Steps
1. Make sure the game is closed.
2. Run the installer. It automatically detects your Steam installation (or click **Browse...** to select your `PUKEY_GODDESS_SHOT_TRICK` folder).
3. Click **Install / Update**, then launch the game via Steam.
4. Press **`F1`** during a match to open or hide the menu.

### Uninstall
Close the game, run the installer again, and click **Uninstall (Restore Vanilla)**.

## Repository Structure

```text
├── mod/
│   └── PukeyCheatMenu/Scripts/main.lua   # Bilingual UE4SS Lua cheat menu mod
├── installer/
│   ├── InstallerApp.cs                   # Single-file EXE GUI installer source (C# / WinForms)
│   ├── installer.ps1                     # Portable ZIP GUI installer source (PowerShell / WinForms)
│   └── Install_or_Uninstall.bat          # Portable launcher
├── README.md                             # English README
├── README_CN.md                          # Chinese README
└── LICENSE                               # MIT License
```

## Notes

- Single-player offline use only. Steam achievements may still unlock while using cheats.
- Tested on Steam v1.0.1 (UE 5.8). If a future game update breaks compatibility, use the installer's **Uninstall** button to restore vanilla files.
- The black UE4SS console window is hidden by default (configurable in the installer). Existing UE4SS mods in `mods.txt` are preserved on install/update.

## Credits & License

- Mod and installer source code are released under the **MIT License**.
- Release packages bundle [RE-UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) (MIT License). All credit for UE4SS goes to its authors.
