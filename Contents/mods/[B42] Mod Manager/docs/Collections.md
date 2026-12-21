# Mod Collections

Collections allow creators to package, balance, and distribute a curated list of modifications as a single cohesive setup. When a player selects a collection in Mod Manager, all mandatory mods in the collection are enabled, unrelated mods are disabled, and load orders are enforced automatically.

Three buttons next to the collection combo report how close the current setup is to the collection and let the player act on demand:

- **SYNC** — pulses while enabled mods fall outside the collection, mandatory mods are disabled, or the authored load order does not match. Hovering shows the affected mods and the available action. Clicking applies the collection: extra mods are disabled, installed collection mods that are turned off are enabled, and the authored order is restored. The changes are not saved until the player clicks ACCEPT (or SORT & ACCEPT).
- **UPDATE** — pulses while collection mods are not installed. Clicking it opens a dialog listing the missing mods that have a direct Workshop link; clicking an entry opens its Workshop page without closing the dialog. When no missing mod has a direct link, the collection's Workshop page opens instead.
- **RESET** — clears the selected collection.

Enabled mods that are not part of the collection stay visible in the list, colored orange like conflicting mods, so they can be disabled manually; once disabled they leave the list.

## Creating a collection

### 1. Assemble the mod list
Enable and test all the modifications you want in your collection in-game to verify stability and compatibility.

### 2. Copy the mod list
1. Open the **MODS** menu in Mod Manager.
2. Click the **SHARE** button on the bottom panel.
3. In the popup window, locate the **COLLECTION (Mods)** row.
4. Click the **COPY** button next to it. This copies a semicolon-separated list of Mod IDs in their verified load order, each with its Workshop ID in square brackets. Do not copy from the `Solo`, `Multiplayer (Mods)` or `Multiplayer (WorkshopItems)`.

### 3. Create your mod
Create a mod with the following structure:

```text
MyCollectionMod/
└── 42.23/
    ├── mod.info
    └── workshop/
        └── collections/
            └── MySurvivalCollection.ini
```

In `42.23/mod.info`, add `require=ModManager`:
```ini
name=My Survival Collection
id=MySurvivalCollection
description=A curated collection of mods.
poster=poster.png
require=ModManager
```

### 4. Add the collection file

Create a `workshop/collections/` folder inside the mod and put one ini file per collection there: `workshop/collections/<collectionId>.ini`. The folder can live in the version folder (`42.23/workshop/collections/`) or in `common/workshop/collections/`; the engine resolves which one applies the same way it resolves `mod.info`. The file name without the extension becomes the collection's stable identifier: only A-Z, a-z, 0-9 and the separators `_ . -` are allowed, the name must start with a letter or digit, and two separators must not stand next to each other.

No Lua is involved: Mod Manager scans the collections folder of every installed mod when it starts, so a collection is detected as soon as the mod is subscribed to — the mod does not have to be enabled for the collection to show up and notify the player. The owner mod is still required: it must be listed in `Mods`, and applying the collection enables and locks it, along with Mod Manager and its dependencies.

A ready template is provided at `42.23/workshop/collections/example.ini`.

```ini
# Name of the collection displayed in Mod Manager. If two registered collections share a name, both entries are shown as Name (modID).
DisplayName=My Survival Collection

# The Workshop ID of your collection, taken from https://steamcommunity.com/workshop/filedetails/?id={workshopID}
WorkshopID=3567084868

# If true, players can change the mod load order and use auto-sorting. If false, the load order is locked to the author's sequence and cannot be changed by players.
AutoSort=true

# Semicolon-separated list of mod IDs with their Workshop IDs in square brackets. Copy it from Mod Manager's share window: MODS -> SHARE -> COLLECTION (Mods). A plain ID without brackets is also valid, but a missing mod without a Workshop ID cannot link to its own page.
Mods=ModLoadOrderSorter_b42[3423660713];ModManager[3567084868];ItemTweaks;VehiclePack;NewMusic;LocalizationFix

# Subset of the Mods list that players are allowed to toggle on or off. Each must be separated by a semicolon. Mods not listed here are mandatory and are always enabled when the collection is applied. Mods listed here but absent from the Mods list are ignored.
Optional=NewMusic;LocalizationFix
```

`DisplayName`, `WorkshopID` (digits only) and `Mods` (must contain `ModManager` and the mod shipping this file) are required; `AutoSort` defaults to `true` when absent; `Optional` is optional. Unknown keys are ignored, and a duplicate key inside the file rejects the collection. A file that fails to parse or validate is not registered, and the rejection is printed to the console log. A `Mods` entry may carry its Workshop ID as `<modID>[<workshopID>]`; a plain ID stays valid but gives no direct Workshop link for the missing-mods dialog. Each mod ID may appear once: repeating it with a different Workshop ID rejects the collection, while repeating the same one is harmless — the first Workshop ID given wins.

`WorkshopID=0` marks the collection as having no Workshop page. The collection itself works normally: missing mods that carry their own Workshop ID make the MODS menu button and the UPDATE button pulse, and the missing-mods dialog lists them. Missing mods without a Workshop ID are not reported; they only show a "This mod is not installed." note in the mod list.

Duplicate collection names across different mods are supported. While two registered collections share a name, both entries in the preset list are shown as `Name (modID)`; with unique names the plain name is displayed.

### Mod rules and behavior

- **Mandatory mods:** Any mod in `Mods` that is not listed in `Optional` is mandatory. If a player disables a mandatory mod, Mod Manager will alert them in the main menu and re-enable it when the collection is applied.
- **Problematic mods exception:** Mandatory mods that produce runtime errors can be disabled freely by the player without warnings or forced re-activation until updated by their author.
- **Optional mods:** Must be a subset of the `Mods` value. If a mod ID appears in `Optional` but is absent from `Mods`, it is ignored. Players can freely enable or disable optional mods.
- **Dependencies of mandatory mods:** If a mandatory mod requires another mod from the list, that dependency effectively becomes mandatory as well: it cannot be toggled off while the collection is applied, even if the author listed it as optional.
- **Automatic protection:** Mod Manager, its dependencies, and the mod shipping the collection are automatically protected while the collection is active. They show a lock icon in the UI, cannot be disabled, and can never be made optional.

## Options

Collection behavior is configured through keys of the ini file:

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| `AutoSort` | `boolean` | `true` | When `true`, players can change the mod load order and use auto-sorting. When `false`, the load order is locked to the author's sequence and cannot be changed by players. |

When `AutoSort` is `false`:
- The manual "MOD ORDER" button is locked.
- If the player's active mod order differs from the collection sequence, Mod Manager requires clicking "SORT & ACCEPT" to restore the author's order.
- If the author's sequence violates load rules (dependencies or load order), the lock is not applied and auto-sorting is used instead.