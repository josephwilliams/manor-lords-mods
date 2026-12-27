# Feral Greyhounds

Every so often, a pack of feral greyhounds turns up in the woods: about 1 to 5 times in a whole playthrough, never before year 2. Livestock draws them: keep sheep, goats or pigs for about two years in a row and a pack is certain to come. It appears in a hunting ground inside your region, but well away from your animals. The news feed at the top of the screen tells you, and clicking the entry takes you to the pack:

> **Feral hounds sighted!** A pack of 4 feral greyhounds roams the woods. Send at least 2 men per hound: a man alone will lose.

Send soldiers to the pack. Each man fights the hound nearest him:

- **Two or more men on a hound kill it** in about 3 seconds.
- **A man alone with a hound loses.** After about 8 seconds he dies, as a combat death, and the hound lives.

Each hound killed puts 1 pelt into your nearest storehouse and 2 small game into your nearest granary, straight away. When the last hound dies, a closing entry sums up the haul. Villagers ignore the pack, and the pack stays until it is killed.

The hounds are the game's own greyhound, the one hunting camps order, so nothing here is new art. The feral ones can wear a darker coat taken from the game's own colour palette (see the first PC test).

**Experimental, not yet tested in the game.** Everything it calls is in the 0.8.048 code listing, but none of it has run on 0.8.117.

## Install

1. Install [UE4SS for Manor Lords](https://www.nexusmods.com/manorlords/mods/485).
2. Copy [`mod/ManorLordsGreyhounds`](mod/ManorLordsGreyhounds) into `ManorLords\Binaries\Win64\ue4ss\Mods\`.
3. Load a save and look for `[ManorLordsGreyhounds]` in `ue4ss\UE4SS.log`.

To turn it off, delete `enabled.txt` from the mod folder, or set it to `0` in `Mods\mods.txt`.

| Key with Ctrl + Shift | Action |
| --- | --- |
| F1 | Self-check: try every game call the mod uses and log PASS or FAIL for each (see below). Every mod in this collection answers F1 |
| F2 | Summon a pack now |
| F5 | Try the next candidate coat colour on the living pack, and log it |

## Settings

Edit [`config.lua`](mod/ManorLordsGreyhounds/Scripts/hounds/config.lua) with the game closed.

| Setting | Default | Meaning |
| --- | --- | --- |
| `arrival.frequency` | `normal` | `off`, `rare`, `normal` or `frequent` |
| `arrival.averageDays` | 1500 / 800 / 400 | Mean in-game days between packs for each frequency |
| `arrival.earliestYear` | 2 | No packs before this year, random or drawn by livestock |
| `livestock.roles` | sheep, lambs, goats, pigs | Animals that draw packs |
| `livestock.guaranteeDays` | 720 | Keep livestock this many game days in a row and a pack comes. Each pack starts the count again |
| `livestock.minDistance` | 150 m | How far from your animals a drawn pack appears |
| `size` | 3 to 5 | Hounds in a pack |
| `coat` | none | The feral coat colour, `{ X, Y, Z }`. None keeps the normal greyhound coat |
| `fight` | 300 cm, 2 men, 3 s, 8 s | Reach, men needed per hound, seconds to kill a hound, seconds before a lone man dies |
| `loot` | 1 pelt, 2 small game | Goods per hound and which buildings they go to |
| `feed.tag` | `enemy` | Picks the news entry's icon and sound. Empty means the log only |

## How it works

- **Where packs appear.** The game doesn't say which hunting ground is which, but wild deer and hares live only in hunting grounds, so a pack appears beside a wild herd. A random pack can be anywhere. A pack drawn by livestock picks a herd inside your regions and at least 150 m from all your animals, and falls back to any far herd if none qualifies.
- **The livestock count.** The game doesn't save script state, so the mod keeps each village's count in `livestock.txt` beside its Scripts folder, by lord name. Without livestock the count starts over.
- **The hounds.** `spawnAnimal` with the game's Hound role, the same call that places other animals.
- **The fight.** Greyhounds in the game have only idle, walk, trot and gallop animations: no attack and no death. The mod therefore decides fights itself, from positions, twice a second of game time. A paused game pauses the fight.
- **The darker coat.** Units take their colours from a palette texture, chosen with `setVAMPColorSchemeUVsForSlot`. That's how the game varies clothing colours, so a darker coat needs no new art if the greyhound's material uses it.

## First test on the PC

1. In a village with a storehouse and a granary, press **Ctrl+Shift+F1** and send me `UE4SS.log`. Each line is PASS or FAIL. The self-check makes three changes, all logged: it adds 1 pelt to your storehouse, adds one news entry, and spawns one test greyhound that it kills a minute later.
2. Within that minute, click the news entry. Check the sentence reads as written, and look at the test greyhound: it wears the first candidate coat.
3. Press **F2**, then **F5** a few times while watching the pack. If a coat looks darker, copy the logged value into `coat`.
4. Walk one soldier into the pack: he should die after about 8 seconds. Walk two men onto one hound: it should die in about 3 seconds, and the pelt and small game should show up in storage.
5. Watch whether soldiers swing at all.

## Not done yet

- **Slow drift between woods.** The game has no callable "walk there" for units, so the pack stays where it appears for now. The next experiment is nudging the lead hound a little at a time, which only the PC can show.
- **Swings.** Soldiers may just stand beside the hound while the fight is decided. `pickAttackAction` might make them swing, still to try.
- **Saves.** The pack is forgotten on reload. The hounds themselves may stay in the world as ordinary greyhounds.
- **Pets.** Some families get a greyhound that follows one of them until they die. Units have `following` and `follower` fields, which is how a hunting hound trails its hunter, so this comes after the pack works.

## Tests

`lua tests/run.lua` runs the rules against a fake game. `python3 tools/package.py` builds `dist/ManorLordsGreyhounds.zip`.
