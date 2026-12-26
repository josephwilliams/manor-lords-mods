# Home Stock

Families lose approval when the market has no clothing, shoes or beverages, even when their own house still holds some. With this mod, goods a family already has at home count as supplied until they run out.

**Planned, not started.** Nothing here runs yet.

## Why C++

The game decides "missing market commodities" in compiled code (`MissingMarketCommodities` in the approval factors). Lua mods can only reach functions that pass through Unreal's reflection system, so a Lua hook would likely change the tooltip and not the approval. This mod has to patch the check itself.

## Plan

1. Find the check. Start from the reflected functions `ARegion::getMarketPercentageSupplied` and `ASMBuildingMaster::GetSupplyCategoriesTriggeringApprovalLoss`, follow them into the native code, and find where the approval entry is recorded.
2. Hook it with a UE4SS C++ mod. For the Clothing, Shoes and Beverage subcategories, count the category as supplied when the family's house still stores goods of that kind (`distributedGoods`).
3. Find the code by byte pattern rather than a fixed address, so small game patches don't break it.

## Needs

- A Windows PC with Visual Studio 2022 to build UE4SS C++ mods. Building UE4SS needs a GitHub account linked to Epic Games for access to Unreal's source.
- The Steam or GOG game executable for analysis. The Game Pass version is encrypted.
