local ModListData = require("ModManager/Util/ModListData");
local ModListUtil = require("ModManager/Util/ModListUtil");
local ModOrderRules = require("ModManager/Util/ModOrderRules");
local RestartChecker = require("ModManager/System/RestartChecker");

local MODS_TOOLTIP_LIMIT = 8;

local CollectionState = {};

CollectionState.PULSE_PERIOD_MS = 280;
CollectionState.PULSE_ALPHA_MIN = 0.05;
CollectionState.PULSE_ALPHA_SPAN = 0.35;
CollectionState.PULSE_COLOR = {r=0.3, g=0.3, b=0.3};

local function getModDisplayName(modId)
    local modInfo = getModInfoByID(modId);
    local name = modInfo and modInfo:getName();
    return (name and name ~= "") and name or modId
end

local function formatActionHint(action, showShortcut)
    local hint = " <RGB:0.6,0.6,0.6> " .. getText("IGUI_mouse_btn_0") .. ": " .. action;
    if showShortcut then
        return " <RGB:0.6,0.6,0.6> " .. getText("IGUI_Key_LSHIFT") .. " + " .. hint
    end
    return hint
end

function CollectionState.getMissingState(collection, resolved)
    local missingMods = {};
    for _, modId in ipairs(collection.mods) do
        if resolved.classification[modId] == "missing" then
            table.insert(missingMods, modId);
        end
    end
    if #missingMods == 0 then
        return nil
    end

    return {
        color = {r=0.2, g=0.8, b=0.2},
        missingMods = missingMods,
        header = getText("UI_mainscreen_updateAvailable_tooltip"),
        action = getText("UI_mainscreen_openCollectionPage_tooltip"),
        collection = collection,
    }
end

function CollectionState.isExtraMod(modId, activeMods, resolved, protectedMods)
    return activeMods:isModActive(modId) and not resolved.listSet[modId] and not protectedMods[modId]
end

function CollectionState.getStates(collection, activeMods, resolved)
    if not collection then
        return {}
    end

    activeMods = activeMods or ActiveMods.getById("default");
    resolved = resolved or ModOrderRules.resolve(collection, { activeMods = activeMods });

    local modArray = activeMods:getMods();
    local protectedMods = ModListUtil.getProtectedModIDs(collection.ownerModID);

    local states = {};

    local extraMods = {};
    for i = 0, modArray:size() - 1 do
        local modId = modArray:get(i);
        if CollectionState.isExtraMod(modId, activeMods, resolved, protectedMods) then
            table.insert(extraMods, getModDisplayName(modId));
        end
    end
    if #extraMods > 0 then
        table.insert(states, {
            color = {r=0.9, g=0.2, b=0.2},
            extraMods = extraMods,
            header = getText("UI_mainscreen_extraModsEnabled_tooltip"),
            action = getText("UI_mainscreen_disableExtraMods_tooltip"),
            collection = collection,
        });
    end

    if not collection.options:get("autoSort")
        and not ModOrderRules.hasOrderConflict(resolved.list)
        and not ModOrderRules.isMemberOrderValid(collection, modArray)
    then
        table.insert(states, {
            color = {r=0.95, g=0.45, b=0.0},
            header = getText("UI_mainscreen_orderMismatch_tooltip"),
            action = getText("UI_mainscreen_fixModOrder_tooltip"),
            collection = collection,
        });
    end

    local disabledMods = {};
    for _, modId in ipairs(resolved.kept) do
        if not activeMods:isModActive(modId) then
            table.insert(disabledMods, getModDisplayName(modId));
        end
    end
    if #disabledMods > 0 then
        table.insert(states, {
            color = {r=0.168, g=0.615, b=0.952},
            disabledMods = disabledMods,
            header = getText("UI_mainscreen_modsNotEnabled_tooltip"),
            action = getText("UI_mainscreen_applyCollectionMods_tooltip"),
            collection = collection,
        });
    end

    local missingState = CollectionState.getMissingState(collection, resolved);
    if missingState then
        table.insert(states, missingState);
    end

    return states
end

function CollectionState.getTooltip(states, showShortcut)
    if #states == 0 then
        return nil
    end

    local action = states[1].action;
    if #states > 1 then
        action = getText("UI_mainscreen_fixConflicts_tooltip");
    end

    local lines = {};
    for i, state in ipairs(states) do
        if i > 1 then
            table.insert(lines, "");
        end
        table.insert(lines, " <RGB:1,1,1> " .. state.header);
        local list = state.missingMods or state.extraMods or state.disabledMods;
        if list then
            local shownCount = math.min(#list, MODS_TOOLTIP_LIMIT);
            for j = 1, shownCount do
                table.insert(lines, " <RGB:" .. state.color.r .. "," .. state.color.g .. "," .. state.color.b .. "> - " .. list[j]);
            end
            if #list > shownCount then
                table.insert(lines, " <RGB:0.6,0.6,0.6> " .. getText("UI_mainscreen_hiddenMissingCount_tooltip", #list - shownCount));
            end
        end
    end
    table.insert(lines, "");
    table.insert(lines, formatActionHint(action, showShortcut));

    return table.concat(lines, "\n")
end

function CollectionState.getActiveCollection()
    local currentKey = ModListData.data.collection;
    return currentKey and MAPI.Collections:get(currentKey)
end

function CollectionState.applyCollectionOrder(collection, activeMods)
    local resolved = ModOrderRules.resolve(collection, { activeMods = activeMods });
    local sortedModIDs = ModSelector.Model:getCollectionFinalOrder(collection, resolved.list);

    local modArray = activeMods:getMods();
    modArray:clear();
    for _, modId in ipairs(sortedModIDs) do
        modArray:add(modId);
    end
end

function CollectionState.applyWithSorting(collection)
    local defaultMods = ActiveMods.getById("default");
    CollectionState.applyCollectionOrder(collection, defaultMods);

    ActiveMods.getById("currentGame"):copyFrom(defaultMods);

    saveModsFile();
    RestartChecker:ResetLua("default", "modsChanged");
end

return CollectionState
