# Manor Lords mods

Unofficial mods for [Manor Lords](https://store.steampowered.com/app/1363080/Manor_Lords/), one folder per mod. All of them load through [UE4SS](https://www.nexusmods.com/manorlords/mods/485) and target game version 0.8.117. None are tested in the game yet. Each mod is its own UE4SS folder, so players can install or turn off any of them alone.

In a loaded village, **Ctrl+Shift+F1** makes every installed mod run its self-check: it tries each game call the mod relies on and writes PASS or FAIL lines to `UE4SS.log`. F6 is left free for [Sandbox Toolbox](https://github.com/carpdeath/sandbox-toolbox), a cheat panel that is handy for testing.

| Mod | What it does | Status |
| --- | --- | --- |
| [dragon](dragon) | A walking wyrm attacks. Your army fights it, and the carcass rots into meat, hides and dung. | Lua prototype with tests; awaiting a Windows playtest |
| [warnings](warnings) | Adds a news-feed entry days before families run out of clothes, shoes or ale while the market has none. Click it to go to the house. | Lua with tests; awaiting a Windows playtest |
| [greyhounds](greyhounds) | A rare pack of feral greyhounds roams the woods, certain to come if you keep livestock. Two men per hound kill it for pelts and small game; one man alone loses. | Lua with tests; awaiting a Windows playtest |
| [home-stock](home-stock) | Families with clothes, shoes or ale at home stop losing approval just because the market stall is empty. | Planned C++ mod; not started |
