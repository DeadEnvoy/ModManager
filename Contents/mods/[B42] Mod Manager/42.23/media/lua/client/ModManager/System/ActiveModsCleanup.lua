if isClient() then return end

require "ModManager/ISUI/ResetOverlay"

local ModListUtil = require("ModManager/Util/ModListUtil");
local RestartChecker = require("ModManager/System/RestartChecker");

local function showOverlay()
    UIManager.clearArrays();
    if MainScreen.instance then
        MainScreen.instance:setVisible(false);
    end

    local overlay = ResetOverlay:new("UI_mods_cleanup_conflicts");
    overlay:initialise();
    overlay:addToUIManager();
end

local function buildDependencyAndConflictMaps(activeSet)
    local declares = {};
    local dependents = {};

    for modId in pairs(activeSet) do
        local modInfo = getModInfoByID(modId);
        if modInfo then
            local req = modInfo:getRequire();
            if req then
                for i = 0, req:size() - 1 do
                    local reqId = req:get(i);
                    reqId = reqId and luautils.trim(reqId);
                    if reqId and reqId ~= "" then
                        dependents[reqId] = dependents[reqId] or {};
                        dependents[reqId][modId] = true;
                    end
                end
            end

            local inc = modInfo:getIncompatible();
            if inc then
                for i = 0, inc:size() - 1 do
                    local otherId = inc:get(i);
                    otherId = otherId and luautils.trim(otherId);
                    if otherId and otherId ~= "" and otherId ~= modId and activeSet[otherId] then
                        declares[modId] = declares[modId] or {};
                        declares[modId][otherId] = true;
                    end
                end
            end
        end
    end

    for modId, targets in pairs(declares) do
        local stack = {};
        for targetId in pairs(targets) do
            table.insert(stack, targetId);
        end
        while #stack > 0 do
            local curr = table.remove(stack);
            local deps = dependents[curr];
            if deps then
                for childId in pairs(deps) do
                    if activeSet[childId] and childId ~= modId and not targets[childId] then
                        targets[childId] = true;
                        table.insert(stack, childId);
                    end
                end
            end
        end
    end

    return declares, dependents
end

local function disableConflictingMods()
    local activeMods = ActiveMods.getById("default");
    local mods = activeMods:getMods();
    if mods:size() <= 1 then return false; end

    local activeSet = {};
    local activeList = {};
    local orderMap = {};
    for i = 0, mods:size() - 1 do
        local modId = mods:get(i);
        activeSet[modId] = true;
        table.insert(activeList, modId);
        orderMap[modId] = i + 1;
    end

    local declares, dependents = buildDependencyAndConflictMaps(activeSet);
    local protected = ModListUtil.getProtectedModIDs();

    local toRemove = {};

    local function markForRemoval(targetId)
        ModListUtil.markForRemoval(targetId, toRemove, activeSet, function(current)
            return dependents[current];
        end);
    end

    local function pickVictim(a, b)
        if protected[a] and not protected[b] then return b; end
        if protected[b] and not protected[a] then return a; end

        if declares[b] and declares[b][a] then
            return (orderMap[a] > orderMap[b]) and a or b;
        end
        return b;
    end

    for _, modId in ipairs(activeList) do
        local targets = declares[modId];
        if activeSet[modId] and not toRemove[modId] and targets then
            for otherId in pairs(targets) do
                if activeSet[otherId] and not toRemove[otherId] then
                    markForRemoval(pickVictim(modId, otherId));
                end
            end
        end
    end

    local hasRemovals = false;
    for _ in pairs(toRemove) do
        hasRemovals = true;
        break;
    end

    if hasRemovals then
        for modId in pairs(toRemove) do
            activeMods:removeMod(modId);
        end
        activeMods:checkMissingMaps();
        saveModsFile();
        return true;
    end
    return false;
end

local resolving = false;

local function onFETick()
    if not resolving then
        resolving = disableConflictingMods();
        if resolving then
            showOverlay();
        else
            Events.OnFETick.Remove(onFETick);
        end
        return
    end
    Events.OnFETick.Remove(onFETick);
    RestartChecker:ResetLua("default", "IncompatibleModsDisabled");
end

Events.OnFETick.Add(onFETick);