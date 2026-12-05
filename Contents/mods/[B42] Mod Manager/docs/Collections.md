# Mod Collections

Collections allow creators to package, balance, and distribute a curated list of modifications as a single cohesive setup. When a player selects a collection in Mod Manager, all mandatory mods in the collection are enabled, unrelated mods are disabled, and load orders are enforced automatically.

Three buttons next to the collection combo report how close the current setup is to the collection and let the player act on demand:

- **SYNC** — pulses while enabled mods fall outside the collection, mandatory mods are disabled, or the authored load order does not match. Hovering shows the affected mods and the available action. Clicking applies the collection: extra mods are disabled, missing mandatory mods are enabled, and the authored order is restored. The changes are not saved until the player clicks ACCEPT (or SORT & ACCEPT).
- **UPDATE** — pulses while collection mods are not installed and opens the collection's Workshop page when clicked.
- **RESET** — clears the selected collection.

Enabled mods that are not part of the collection stay visible in the list, colored orange like conflicting mods, so they can be disabled manually; once disabled they leave the list.

## Creating a collection

### 1. Assemble the mod list
Enable and test all the modifications you want in your collection in-game to verify stability and compatibility.

### 2. Copy the mod list
1. Open the **MODS** menu in Mod Manager.
2. Click the **SHARE** button on the bottom panel.
3. In the popup window, locate the **Multiplayer (Mods)** row.
4. Click the **COPY** button next to it. This copies a clean, semicolon-separated list of Mod IDs in their verified load order. Do not copy from the `Solo` or `WorkshopItems` rows.

### 3. Create your mod
Create a mod with the following structure:

```text
MyCollectionMod/
└── 42.20/
    ├── mod.info
    └── media/
        └── lua/
            └── client/
                └── MyCollection.lua
```

In `42.20/mod.info`, add `require=ModManager`:
```ini
name=My Survival Collection
id=MySurvivalCollection
description=A curated collection of mods.
poster=poster.png
require=ModManager
```

### 4. Register the collection
The registration file must be under `media/lua/client/` — registration is a client-side feature, dedicated servers do not load these scripts.

In `42.20/media/lua/client/MyCollection.lua`, call `MAPI.Collections:create(...)`:

```lua
-- All mods in the collection (copied from the Share dialog)
local mods = "ModLoadOrderSorter_b42;ModManager;ItemTweaks;VehiclePack;NewMusic;LocalizationFix"

-- Subset of mods from the list above that the player is allowed to toggle on or off
local optionalMods = "NewMusic;LocalizationFix"

local collection = MAPI.Collections:create(
    "My Survival Collection",
    3480895858,
    mods,
    optionalMods
)

-- Optional: lock the author-defined load order instead of allowing auto-sorting
collection.options:set("autoSort", false)
```

## API reference

### `MAPI.Collections:create(name, workshopID, mods, optional)`

Registers a collection in Mod Manager.

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `name` | `string` | Yes | Display name of the collection shown in presets and tooltips. |
| `workshopID` | `number` or `string` | Yes | Steam Workshop ID of the collection or item. Used to direct players to the Workshop page if mods are missing. |
| `mods` | `string` | Yes | Semicolon-separated string of all Mod IDs included in the collection (must include `ModManager`). |
| `optional` | `string` | No | Semicolon-separated string of Mod IDs from `mods` that players are permitted to toggle on and off. |

**Returns:** The created `Collection` object, or `nil` if the registration is invalid.

Duplicate collection names across different mods are supported. While two active collections share a name, both entries in the preset list are shown as `Name (modID)`; with unique names the plain name is displayed.

### Mod rules and behavior

- **Mandatory mods:** Any mod in `mods` that is not listed in `optional` is mandatory. If a player disables a mandatory mod, Mod Manager will alert them in the main menu and re-enable it when the collection is applied.
- **Problematic mods exception:** Mandatory mods that produce runtime errors can be disabled freely by the player without warnings or forced re-activation until updated by their author.
- **Optional mods:** Must be a subset of the `mods` string. If a mod ID appears in `optional` but is absent from `mods`, it is ignored. Players can freely enable or disable optional mods.
- **Dependencies of mandatory mods:** If a mandatory mod requires another mod from the list, that dependency effectively becomes mandatory as well: it cannot be toggled off while the collection is applied, even if the author listed it as optional.
- **Automatic protection:** Mod Manager, its dependencies, and the mod registering the collection are automatically protected while the collection is active. They show a lock icon in the UI, cannot be disabled, and can never be made optional.

## Options

Collection behavior can be configured via `collection.options`:

```lua
collection.options:set("autoSort", false)
```

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| `autoSort` | `boolean` | `true` | When `true`, players can change the mod load order and use auto-sorting. When `false`, the load order is locked to the author's sequence and cannot be changed by players. |

When `autoSort` is `false`:
- The manual "MODS ORDER" button is locked.
- If the player's active mod order differs from the collection sequence, Mod Manager requires clicking "SORT & ACCEPT" to restore the author's order.
- If the author's sequence violates load rules (dependencies or load order), the lock is not applied and auto-sorting is used instead.