# 1.7.8
**FIXES**
- Fixed the `WorkshopItems` sync leaving garbage values of uninstalled mods behind.

**MODDING**
- Collection mod storage and tracking have been improved (documentation updated).

**TECHNICAL**
- Malformed mod data entries are now repaired or skipped on save.

# 1.7.7
**FIXES**
- Removal of a leftover server profile snapshot, in case of a possible crash during editing, now happens only at game launch.

# 1.7.6
**FIXES**
- Fixed a crash when publishing a mod with links in its changelog, caused by Kahlua's `string.gsub` not passing all captures to replacement functions.

# 1.7.5
**UI**
- Added a tickbox to `SaveModsWindow` that shows only the changed mods.

**FIXES**
- Fixed a mod with copies in several Workshop items sharing the same Mod ID being falsely detected as updated on every launch.

**TECHNICAL**
- The server settings window has been reworked.
    - A newly created server profile is now kept in memory until the user saves it.
    - `Mods` and `WorkshopItems` are no longer synchronized wholesale: each mod's Workshop ID is now linked/unlinked at the moment it is added/removed.
    - Added the ability to link and unlink a mod's Workshop ID individually.
- Added a compatibility patch for [Error Magnifier](https://steamcommunity.com/sharedfiles/filedetails/?id=2896041179) fixing false positive bug reports for ZLib.
- Local mods are now included in "MULTIPLAYER (MODS)" (`ModShareWindow`).

# 1.7.4
**UI**
- The "CONTINUE" button is now hidden instead of disabled when a save cannot be loaded.
- When a new collection is detected, a corresponding notification is shown if no other collection is assigned.
- If the mod load order of a collection is violated (`autoSort = false`), hovering over the "MOD ORDER" & "ACCEPT" buttons now shows a tooltip.
- Hidden mods are no longer shown by the search unless the corresponding filter is enabled.
- The disabled "PLAY" button now shows a tooltip when a save cannot be loaded.

**FIXES**
- Fixed a vanilla bug where deleting a renamed save attempted to delete it by its old name.
- Fixed a vanilla bug where, with an active search filter, deleting the last save matching the filter made the game believe there were no saves left and start the new game creation process, making the saves window impossible to reopen.
- Fixed a vanilla bug where deleting or renaming a save did not update the "CONTINUE" button, leaving it pointing at a save that no longer existed.

**MODDING**
- Collection registration moved from a Lua API call to a `workshop/collections/<collectionId>.ini` file shipped inside the mod: a collection is detected as soon as its mod is subscribed, without enabling it.

**TECHNICAL**
- The quick server profile editing mode have been restored.
- When the server sandbox options list is rebuilt, the profile is no longer saved automatically: its values are restored from memory instead.
- When an error occurs in a mod that uses `Functions` (ZLib), additional logging is now printed.

# 1.7.3
**TECHNICAL**
- Restoration of the standard storage directory for mod options and presets.

# 1.7.2
**FIXES**
- Fixed an error preventing server profiles from being loaded or saved.
    - The developers restricted mods from working with vanilla files, so the quick server profile editing mode has been removed.

**MODDING**
- The collection storage format used at registration has been changed to avoid conflicts with identical names.

# 1.7.1
**FIXES**
- Fixed a crash when opening the Mod Options screen if any mod registered a text entry option.

# 1.7.0
**UI**
- Added an indicator for mods that cause errors.
    - Any mods (excluding local ones) that triggered errors during gameplay are now tracked.
        - The error counter resets only after the mod is updated by its author, assuming the issues were fixed.
    - This system is not a replacement for [errorMagnifier](https://steamcommunity.com/sharedfiles/filedetails/?id=2896041179); it only serves to track problematic mods, providing basic information about previously captured errors (not necessarily from the current session).
- Added the ability to filter and favorite saves.
- The "Back" button in the mod selection window now discards changes immediately without a confirmation dialog.
- The mod list rows respond to hovering their controls with a smooth fade, hinting that they are clickable.
    - The enable/disable checkbox border brightens when hovered & the favorite star highlights when hovered, in both favorited and unfavorited states.
- The "Up to date" flag has been removed since it did not display reliable information.

**FIXES**
- Fixed several Mod Options screen issues where its behavior diverged from vanilla.
    - Options disabled by their author at registration are no longer rendered as interactive, per item for "multiple tickbox" options as well.
    - The `onChangeApply` callback now fires on Apply with the final value and only when it actually changed, per changed item for "multiple tickbox" options.
    - Button options no longer lose the target object and the fourth callback argument; a button with a handler but no arguments keeps its handler.
    - Mod keybinds now support Shift/Ctrl modifiers: shown on the button, checked during conflict detection with vanilla and other mod binds, reverted together with the key on Back, and reset on Clear/Default.
    - Values changed by mods at runtime are no longer reverted to the saved file state on every screen open and after Apply.
    - The duplicate keybind dialog no longer closes after the first "Keep" when several binds conflict with the same key, and its "Clear" also clears the conflicting mod bind.
- Mod Options (PZAPI) are now stored and tracked correctly.
    - Fixed an option being assigned a value of the wrong type: when a mod author changed the option type but kept the same id, vanilla copied the old saved value to the new option as is. A value is no longer applied when its type does not match the option's.
    - Fixed saved values being lost when the options file is written before being read for the first time in a session: if a mod called `save()` before `load()`, vanilla overwrote `ModOptions.ini` and dropped the option lines of disabled and removed mods. Missing lines are now re-read from disk before writing.
- Fixed incompatible mods being enabled when choosing the "Enable all" option ([#23](https://github.com/DeadEnvoy/ModManager/issues/23)).
- Fixed a possible Workshop ID duplication when sharing a preset with multiple mods from the same Workshop item.
- Fixed incorrect Markdown conversion of links with escaped square brackets.

**MODDING**
- Added the ability to create collections (documentation is located in the project root).
    - For players: this system is designed for cohesive mod packs. Mods in a collection are not freely toggleable. Mod Manager warns about disabled mandatory mods and re-enables them when the collection is applied; only problematic mods and mods marked as optional by the collection author can stay off. This allows creating balanced or stylized bundles of fully compatible mods that require no initial setup from the player.
- Changed how author support platforms are specified in `mod.info`.
- Added `OnRenameSave` and `OnDeleteSave` events, allowing save renames and deletions to be intercepted.
- Documentation has been updated to reflect the latest changes.

**TECHNICAL**
- The mod data storage system has been completely rewritten and optimized.
- Improved mod selector performance and stability.
    - The mod list now redraws only visible rows, removing UI lag with large mod counts.
    - Toggling a mod's enabled, favorite, or hidden state no longer re-evaluates the entire mod list, so single clicks stay instant with large mod counts.
    - Reverting unsaved changes after mass enabling no longer freezes the game for several seconds.
- When a mod containing assets that are only initialized at game launch is enabled or disabled, restarting the game will be suggested.
    - While the system covers all known causes that require a restart, edge cases are possible: conflicts are only checked against vanilla game files; the system cannot check whether a specific model is kept in the game's memory, so the warning is sometimes shown unnecessarily; rare overrides of built-in models may go unnoticed.
- If the mods in a save differ from the active ones, updating them will be suggested (the mods in the save will be overwritten with the current ones).
    - Exception: the save cannot be loaded due to maps present in it being missing.
- Conflicts between active mods are now checked and resolved on game launch.
- Added incompatibility with [Mod Comparer](https://steamcommunity.com/sharedfiles/filedetails/?id=3019672735).

# 1.6.3
**MODDING**
- Improved Markdown changelog conversion to Steam BBCode when publishing mods.
    - Fixed an issue where links preceded by bold text produced corrupted BBCode tags.
    - Underscores inside identifiers and filenames (e.g., `UI_modinfopanel_AM` or `__index`) no longer trigger italic formatting.
    - Single backticks are now preserved as raw text instead of converting into `[code]` blocks.

**TECHNICAL**
- Added compatibility with [ZombieBuddy](https://steamcommunity.com/sharedfiles/filedetails/?id=3619862853).
    - Its built-in auto-sorting feature is forcibly disabled and replaced with custom rules via [Mod Load Order Sorter](https://steamcommunity.com/sharedfiles/filedetails/?id=3423660713).
- Mod search now accounts for dependencies.

# 1.6.2
**FIXES**
- Fixed an intermittent crash on main menu entry when a Steam Workshop query was still pending during a Lua reset.

**TECHNICAL**
- Replaced `loadstring` (removed in 42.20.4) with a manual parser for saved mod list data (thanks to [SantaGitHub](https://github.com/SantaGitHub)).

# 1.6.1
**UI**
- The inline mod removal button in the server settings window has been removed for correct change processing.

**FIXES**
- Fixed incorrect display of the "UI_ServerSettings_ListOfMods" string outside the server settings window.

**TECHNICAL**
- Handled cases where the mod manager was missing on the server and UI changes were not applied ([#15](https://github.com/DeadEnvoy/ModManager/issues/15)).
    - Adding [Mod Manager](https://steamcommunity.com/sharedfiles/filedetails/?id=3567084868) and/or [Mod Load Order Sorter](https://steamcommunity.com/sharedfiles/filedetails/?id=3423660713) to the server is now optional — they are always active without being added to the server's mod profile.
- Changing the server's mod list now triggers a Lua reset to correctly display the updated sandbox options list.
    - The reset is only triggered if one of the removed or added mods has sandbox options.

# 1.6.0
**UI**
- The server profile creation and configuration process has been reworked.
    - Lua reset when navigating to the server settings screen has been restored to correctly display all sandbox options.
    - Server profile editing is now split into quick and full modes.
        - Quick: allows editing only the core server settings without the ability to change the mod list, available maps, or spawn regions.
        - Full: the standard server settings editing mode with no restrictions (requires a Lua reset).
- Visual display of invalid mods in the server settings has been improved.
    - Mods that cannot be downloaded by clients (local-only) are now highlighted in red.
    - Added a mod counter showing the total number of mods used by the server along with a local/non-local breakdown.
- The mod counter now shows separately how many mods were enabled and disabled relative to the saved state.

**FIXES**
- Removed reference to a non-existent file ([#7](https://github.com/DeadEnvoy/ModManager/issues/7)).
- Fixed ModOptionsScreen crash on translations with % characters ([#11](https://github.com/DeadEnvoy/ModManager/issues/11)).

**MODDING**
- Integrated the "ZLib" library.
    - Added `Functions` hook system: `PreHook` and `PostHook` allow subscribing to method calls in observer mode.

**TECHNICAL**
- Workshop data storage and retrieval have been reworked.
    - The hourly rate limit for fetching mod data from the Steam Workshop has been removed.
        - Since all requests go directly through the Steamworks SDK and no documented rate limits could be found for them (unlike HTTP), the decision was made to drop the limit entirely.
    - Mods that were downloaded but later removed from the Workshop now show that status and cannot be added to the server export list (Mods and WorkshopItems).
    - Workshop data is now fetched once per session instead of on every main menu entry.

# 1.5.7
**FIXES**
- Fixed a bug where mod data could not be saved or updated ([#5](https://github.com/DeadEnvoy/ModManager/issues/5)).
    - The 42.20.0 update restricted `getFileWriter` to a whitelist of extensions (ini, cfg, txt, log) — .lua files are no longer writable. Existing data is migrated to .ini automatically on first launch.

# 1.5.6
**UI**
- Improved the tooltip that appears when hovering over the incompatible mods block if the text overflows.
- [Mod Update and Alert System](https://steamcommunity.com/sharedfiles/filedetails/?id=3077900375).
    - When no mods have been updated in the last two weeks, a notice is shown instead of an empty panel.

**FIXES**
- Fixed missing "Exit to Main Menu" option introduced in the 42.20.0 update.

**TECHNICAL**
- 42.18 - 42.19 support has been discontinued.

# 1.5.5
**FIXES**
- Fixed missing "Choose mods" button broken by the latest update (42.19.0).

# 1.5.4
**FIXES**
- Fixed an issue with an invalid tooltip key ([#4](https://github.com/DeadEnvoy/ModManager/issues/4)).

# 1.5.3
**FIXES**
- Server settings performance and stability.
    - Optimized batch adding of mods and maps.
    - Fixed a crash in the server settings screen caused by invalid map data.
    - Fixed the comboBox refresh order when adding a map.

# 1.5.2
**UI**
- Added a fallback icon for mods that don't provide one.
- Mods whose authors accept donations now show a support indicator.

**MODDING**
- Mod authors can now add support options to mod.info.
    - Supported services: Ko-fi, Buy Me a Coffee, Patreon, Boosty, DonationAlerts, Tribute.
- Fixed Markdown-to-plain-text conversion for quoted links and issue references.

**FIXES**
- Fixed a crash when opening the mod list ([#1](https://github.com/DeadEnvoy/ModManager/issues/1)).

# 1.5.1
**MODDING**
- The list of assignable categories has been adjusted.
    - Added 11 new categories: "Animations", "Climate", "Equipment", "Immersion", "Lighting", "Overhaul", "Performance", "Roleplay", "Utility", "Voices" and "Zombies".
    - Removed categories: "Hardmode" and "Military".

**FIXES**
- Fixed duplication in Russian localization.

# 1.5.0
**NEW**
- Server settings screen has been redesigned and simplified.
    - Navigating to the server settings screen no longer triggers a Lua reset.
    - "Mods", "Maps", and "Spawnpoints" tabs have been fixed and improved, while "Steam Workshop" has been removed.
    - Full synchronization between server "Mods" and "WorkshopItems" has been added.
    - Maps and spawn points now account for their lots when added/removed.
- Added the ability to categorize modifications.
    - Authors can now assign one of over 30 categories to their modifications.
    - Players can manually assign a category to a modification, but only if the author hasn't done so.

**UI**
- The modifications window has undergone changes.
    - Category filtering has been added.
    - "Add" and "Share" buttons have been returned to the main window.
    - A warning dialog now appears when deleting a preset.
- The mod information panel has been improved.
    - Mod category display has been added.
    - If a mod name exceeds the allowed length, it will be truncated.
    - Hovering over a truncated name will display it in its original form.
    - The compatible mods panel has been simplified, and the incompatible mods panel has been improved.
- Changelog display in the mod panel has been improved.
    - Information about older versions is now displayed in a semi-transparent style.
- Windows, icons, and UI elements now adapt to resolution.

**MODDING**
- A documentation section has been added to the project directory.
- Publishing modifications to Steam Workshop has been changed.
    - Automatic conversion of Markdown changelog format to Steam BBCode has been added.
    - The ability to choose changelog format when publishing a mod has been removed.
- Adding images to the mod settings window has been simplified.

**FIXES**
- [Mod Update and Alert System](https://steamcommunity.com/sharedfiles/filedetails/?id=3077900375).
    - Added pcall wrapper to prevent crash on Linux when mod is missing.
    - Markdown file parsing method has been adapted to the new format.
- Fixed a bug where the changelog scrollbar did not respond to clicks.
- Fixed a bug where changelog text overlapped the scrollbar.
- Fixed a bug with incorrect display of the number of active mods.
- Fixed a bug where the "Hidden" flag was not applied.
- Fixed a bug with non-ASCII character display.

**TECHNICAL**
- The method of storing mod data has been optimized and improved.
- Added incompatibility with [Zed's Better ModList](https://steamcommunity.com/sharedfiles/filedetails/?id=3709229404), [Workshop Update Checker](https://steamcommunity.com/sharedfiles/filedetails/?id=3628835042), [Better Server Settings](https://steamcommunity.com/sharedfiles/filedetails/?id=2756434288), and [Multiplayer UI](https://steamcommunity.com/sharedfiles/filedetails/?id=3721379606).
- Localization in all languages has been updated taking into account the typography features of each.
- 42.12.0 - 42.16.2 support has been discontinued.

# 1.4.1
- Updated mod Workshop ID detection logic.
- All localization files migrated to the new format.
- Added an option to select changelog formatting when publishing mods to the Steam Workshop.
- Added automatic conversion of the old preset format (including backward compatibility).
- Added path display for local modifications (Workshop, Mods).
- Fixed a bug where mod settings might not apply.

# 1.4.0
- Added preset manager.
- Added Workshop ID export for modifications.
- Mod Manager is no longer affected by mass disabling.
- Hidden mods are no longer affected by mass enabling.
- Hidden mods are automatically unhidden when enabled.
- Completely refactored ModOptionsScreen code (reduced from ~1500 to ~800 lines).
- Added auto-fill for Change Notes when publishing a mod (if Changelog is detected).
- Changed Mod Manager data reading and saving method.
- Favorite icon now only appears on hover.
- Removed unnecessary dependencies.

# 1.3.1
- Added "Better Server Settings" as a dependency (42.13+).
- Added a rate limit for requests to Steam and a new method for sending/receiving them.
- ChuckleberryFinnAlertSystem now displays all mods that have been updated in the last two weeks (if they have a Changelog).

# 1.3.0
- Added sorting by update date.
- Simplified mod information panel.
- Added last update date display to mod panel.
- Added status display for up-to-date and outdated mods.
- Fixed vanilla bugs where the game couldn't find Workshop ID and mod dependencies.
- Fixed bug where mod panel might not update during navigation.
- Added accelerated navigation when holding arrow keys.
- Added localization for all mod panel labels.

Note: While update tracking works correctly, Steam doesn't always return the proper state (Outdated/NeedsUpdate) for mods, so you shouldn't rely solely on the "Up to date" status. Check for mod updates manually using the sort by last update date feature.

# 1.2.0
- Merged changes from updated original files.
- Added arrow key navigation between mods and toggle via spacebar.
- Optimized dependency storage architecture & vanilla logic for bulk enabling/disabling mods.
- Added coloring for enabling mods to distinguish from active ones.
- Fixed incorrect button position in pause menu (multiplayer).
- Added display of total mod count.
- Updated localization.

# 1.1.0
- Mod search now always displays hidden mods.
- Added the ability for mod authors to add images in the configuration window.
- Added a warning dialog when disabling library mods and those that other mods depend on.
- The width of the mod tabs area has been limited.

# 1.0.8
- Minor fixes and code refactoring.

# 1.0.7
- Fixed compatibility issue with mods that add their own settings directly to MainOptions.

# 1.0.6
- The mod settings window remembers the last selected mod before sorting is applied.

# 1.0.5
- ModOptionsScreen: Sorting was restored.

# 1.0.4
- ModOptionsScreen: Sorting was temporarily disabled.

# 1.0.3
- Adjusted the minimum width for the mod tabs area.
- Added a name/date sorting option for the mod settings window.
- Fixed a bug with incorrect key assignment and initialization.

# 1.0.2
- Fixed a bug where saved mod settings weren't loading when starting the game.

# 1.0.1
- Added a search field for modification settings.
- Changed the color of the "SORT & ACCEPT" button.
- Adjusted the width of the modification settings window.
- Fixed a bug where element descriptions weren't rendering.
- Fixed incompatibility with Change Sandbox Options.

# 1.0.0
- Initial release.