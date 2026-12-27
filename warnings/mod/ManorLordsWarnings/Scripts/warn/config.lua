-- Edit with the game closed. Numbers are Manor Lords enum values from the 0.8.048 header dump.
return {
    days = 10,          -- warn when families need a good within this many in-game days
    marketBelow = 0,    -- ...and the market supplies at most this percent of it
    checkMs = 2000,     -- how often to look for a new in-game day, in real milliseconds

    -- Each warning is an entry in the game's news feed at the top of the screen. Clicking it moves
    -- the camera to the house that runs out first. tag picks the entry's icon and sound: the co-op mod
    -- uses storage, injury, death and enemy on 0.8.117, and the Ctrl+Shift+F1 self-check logs the tags of the
    -- entries currently shown. Empty tag: warnings go to UE4SS.log only.
    feed = { tag = "storage" },

    -- Turn any warning off with on = false. The game already warns "Running out of Food!" and
    -- "Running out of Fuel!", so those are not repeated here.
    -- subcategory: EItemSubcategory. market: EResidentialRequirement and EItemSubcategory for
    -- getMarketPercentageSupplied.
    needs = {
        { key = "clothes", label = "clothes", on = true, subcategory = 19, market = { 3, 19 } },
        { key = "shoes",   label = "shoes",   on = true, subcategory = 20, market = { 3, 20 } },
        { key = "ale",     label = "ale",     on = true, subcategory = 21, market = { 3, 21 } },
    },
}
