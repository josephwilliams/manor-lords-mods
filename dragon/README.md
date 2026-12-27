# Manor Lords Dragon

One enemy squad, one walking wyrm. The squad supplies movement, opponents and casualties. A collision-free dragon follows the surviving soldiers, bites in front and sweeps its tail behind. The final soldier's death ends the encounter.

**Experimental Lua prototype.** The default mode logs what the dragon would do. It needs no model and makes no combat changes. The visual and hidden-squad modes need separately cooked Unreal assets. There is no dragon model in this repository. The game bindings and rendering still need a Windows playtest.

## Try it on Windows

1. Use a disposable single-player save with a visible enemy squad. The first test targets [Manor Lords 0.8.117 on Steam](https://store.steampowered.com/app/1363080/Manor_Lords/) and [UE4SS 4.0.0 for Manor Lords](https://www.nexusmods.com/manorlords/mods/485).
2. Close the game. Copy [`mod/ManorLordsDragon`](mod/ManorLordsDragon) into `ManorLords\Binaries\Win64\ue4ss\Mods\`. Check for `Mods\ManorLordsDragon\Scripts\main.lua` and `Mods\ManorLordsDragon\enabled.txt`. If the loader has an explicit disabled entry for this mod in `mods.txt`, enable it.
3. Load the save and look for `[ManorLordsDragon]` in `ue4ss\UE4SS.log`. Hold **Ctrl + Shift** for all keys below. Start with **F1 → F7 → F9**. Press **F10** to stop. F6 is left free because Sandbox Toolbox opens its panel on it.

| Key with Ctrl + Shift | Action |
| --- | --- |
| F1 | Self-check: try every game call the mod uses and log PASS or FAIL for each, then the relevant fields and functions on the installed build. Changes nothing. Every mod in this collection answers F1. |
| F7 | Select the next confirmed hostile squad and log its ID, headcount and approximate coordinates. |
| F8 | Place an idle dragon five metres along world Y from the first player ox. Requires the cooked mesh and idle animation. |
| F9 | Recheck the selection and start the configured mode. |
| F10 | Stop tracking, remove the visual and attempt to restore the original squad. |
| F11 | Summon a dragon now: spawn one raider squad and wrap the smallest new hostile squad in the configured mode. Spawns real raiders even in `observe`. |

### What changes in each mode

Edit [config.lua](mod/ManorLordsDragon/Scripts/wyrm/config.lua) with the game closed. Start with `observe`, then verify the ox preview before advancing.

| Mode | Effect |
| --- | --- |
| `observe` | Read positions and facing, report formation fit, predict attack contacts and death. |
| `follow` | Add the animated mesh. Keep the squad visible and use actual clip progress for predicted hits. |
| `wrap` | Also mask bodies, equipment and banners, raise morale and zero four attack fields. Abort if more than a quarter of the soldiers stay outside the configured footprint for three seconds. |

When the squad is wiped out in `follow` or `wrap`, the body stays as a carcass. It holds the last frame of the death clip, rots over the following game days, then sinks and disappears. In `wrap` the fallen proxy soldiers stay hidden under it, and the lord's treasury gains `carcass.gold` once. The game does not save script-spawned actors, so the mod records each carcass in `carcasses.txt` beside the `Scripts` folder and rebuilds it after a load. Delete that file with the game closed to clear every carcass.

To work a carcass, build a hunting camp within 40 metres of it and assign families as usual. Once a day, up to three families across the camps in reach butcher it. Meat comes while it is fresh, hides until it is well rotten, and dung in the middle stage. The goods go into the camps' own storage. Each good has a fixed total, so the carcass runs out. The workplace types, reach and yields are in `carcass.work` in the config.

**Keep `lethal = false` while validating the mod.** Setting it to true in `wrap` invokes a game death function on player soldiers in reach at contact. Stopping cannot undo casualties or recover a save. Native combat still runs in every mode. Never overwrite a real campaign during testing.

## Development

Run `lua5.4 tests/run.lua` from the repository root. The tests exercise the encounter rules and run the mod entry point with simulated UE4SS objects. Run `python3 tools/package.py` to make `dist/ManorLordsDragon.zip` for extraction into the loader's Mods folder.

- [Roadmap: from walking wyrm to fire drake](docs/roadmap.md)
- [Windows test plan and binding notes](docs/playtest.md)
- [Three four-legged dragon candidates](docs/models.md)
- [Unreal content paths and animation setup](docs/visual.md)

A dragon arrives as one raider squad from the game's own `spawnRaiders`, on demand with F11 or on random days once `arrival.frequency` is set. Arrival is off by default. The game still announces the squad as ordinary raiders, and its size is whatever the game spawns. The script never teleports soldiers into place. No game files, third-party assets or mod loader are bundled. Unofficial fan project.
