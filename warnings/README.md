# Village Warnings

A heads-up before your families run out of clothes, shoes or ale. The game already warns "Running out of Food!" and "Running out of Fuel!", but for these three it only tells you once families are already going without. This mod warns days earlier, while there's still time to restock the market.

Once per in-game day it checks every region you hold. When families will need clothes, shoes or ale within 10 days and the market has none, it adds one entry to the game's news feed at the top of the screen:

> **Running out of Clothes!** 4 families in Wirnitz need clothes within 10 days, and the market has none.

Click the entry and the camera goes to the house that runs out first. The mod adds one entry per shortage, not one per house, and adds it again only after the shortage clears and comes back. It reads the game and only adds feed entries, so it's safe to add to or remove from a save.

**Experimental, not yet tested in the game.** The co-op mod adds news entries the same way on 0.8.117 and reads the same family list. The per-family countdowns and the market call come from the 0.8.048 code listing and still need checking on a Windows PC.

## Install

1. Install [UE4SS for Manor Lords](https://www.nexusmods.com/manorlords/mods/485).
2. Copy [`mod/ManorLordsWarnings`](mod/ManorLordsWarnings) into `ManorLords\Binaries\Win64\ue4ss\Mods\`.
3. Load a save and look for `[ManorLordsWarnings]` in `ue4ss\UE4SS.log`.

To turn it off, delete `enabled.txt` from the mod folder, or set it to `0` in `Mods\mods.txt`.

| Key with Ctrl + Shift | Action |
| --- | --- |
| F1 | Self-check: try every game call the mod uses and log PASS or FAIL for each, with each region's families, countdowns and market supply. Every mod in this collection answers F1 |
| F3 | Add every shortage coming now to the news feed, including ones already shown |

## Settings

Edit [`config.lua`](mod/ManorLordsWarnings/Scripts/warn/config.lua) with the game closed.

| Setting | Default | Meaning |
| --- | --- | --- |
| `days` | 10 | How far ahead to warn, in in-game days |
| `marketBelow` | 0 | Warn only when the market supplies at most this percent |
| `needs` | all on | Set `on = false` to silence clothes, shoes or ale |
| `feed.tag` | `storage` | Picks the news entry's icon and sound. Empty means warnings go to the log only |

## First test on the PC

1. Press **F1** in a village and send me `UE4SS.log`. Each line is PASS or FAIL. The only change it makes is one news entry. If the countdowns line fails, it lists the subcategories the game does report, so `config.lua` can be fixed.
2. Check the logged market percentages against the game's market supply meter.
3. Check the self-check's news entry shows its sentence as written. The game's own entries use text keys, so a plain sentence might show differently. Click it and check the camera goes to a house.
4. If the icon looks wrong, pick another tag from the self-check's news feed line and put it in `feed.tag`.

## Tests

`lua tests/run.lua` runs the rules against a fake game. `python3 tools/package.py` builds `dist/ManorLordsWarnings.zip`.
