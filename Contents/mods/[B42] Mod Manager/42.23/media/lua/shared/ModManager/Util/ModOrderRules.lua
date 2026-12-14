if isServer() then return end

local ModListData = require("ModManager/Util/ModListData");
local ModListUtil = require("ModManager/Util/ModListUtil");

local ModOrderRules = {};

local function getIncompatibles(modId, cache)
    local inc = cache[modId];
    if inc == nil then
        inc = {};
        local modInfo = getModInfoByID(modId);
        local declared = modInfo and modInfo:getIncompatible();
        if declared then
            for i = 0, declared:size() - 1 do
                local otherId = declared:get(i);
                otherId = otherId and luautils.trim(otherId);
                if otherId and otherId ~= "" and otherId ~= modId then
                    inc[otherId] = true;
                end
            end
        end
        cache[modId] = inc;
    end
    return inc
end

local function conflictsWith(modId, otherId, cache)
    return getIncompatibles(modId, cache)[otherId] == true or getIncompatibles(otherId, cache)[modId] == true
end

local function collectRequireClosure(modId, cache)
    local closure = cache[modId];
    if closure == nil then
        closure = ModListUtil.getRequiredMods({ modId });
        cache[modId] = closure;
    end
    return closure
end

local function conflictsWithProtected(modId, protectedMods, incompatiblesCache, closureCache)
    for current in pairs(collectRequireClosure(modId, closureCache)) do
        if not protectedMods[current] then
            for protectedId in pairs(protectedMods) do
                if conflictsWith(current, protectedId, incompatiblesCache) then
                    return true
                end
            end
        end
    end
    return false
end

local function removeFromOrdered(list, set, modId)
    for i, id in ipairs(list) do
        if id == modId then
            table.remove(list, i);
            set[modId] = nil;
            return
        end
    end
end

local function addAll(dest, list)
    if not list then
        return dest
    end
    if type(list) == "table" then
        for _, id in ipairs(list) do
            id = id and luautils.trim(id);
            if id and id ~= "" then
                dest[id] = true;
            end
        end
    else
        for i = 0, list:size() - 1 do
            local id = list:get(i);
            id = id and luautils.trim(id);
            if id and id ~= "" then
                dest[id] = true;
            end
        end
    end
    return dest
end

local function copySet(dest, src)
    for id in pairs(src) do
        dest[id] = true;
    end
    return dest
end

local function copyRules(rules)
    local copy = {
        loadAfter = {},
        loadBefore = {},
        require = {},
    };
    copySet(copy.loadAfter, rules.loadAfter);
    copySet(copy.loadBefore, rules.loadBefore);
    copySet(copy.require, rules.require);
    return copy
end

local modInfoRulesCache = {};
local modRulesCache = {};
local mlosRulesRef = nil;

local function getModInfoRules(modId)
    if modInfoRulesCache[modId] then
        return modInfoRulesCache[modId];
    end

    local rules = {
        loadAfter = {},
        loadBefore = {},
        require = {},
    };

    local modInfo = getModInfoByID(modId);
    if modInfo then
        addAll(rules.require, modInfo:getRequire());
        addAll(rules.loadAfter, modInfo:getLoadAfter());
        addAll(rules.loadBefore, modInfo:getLoadBefore());
    end

    modInfoRulesCache[modId] = rules;
    return rules
end

function ModOrderRules.getModRules(modId)
    local MLOS_sorting = require("OptionScreens/ModSelector/MLOS_sorting");
    local mlosRules = MLOS_sorting and MLOS_sorting:readSortingRules();

    if mlosRules ~= mlosRulesRef then
        modRulesCache = {};
        mlosRulesRef = mlosRules;
    end

    if modRulesCache[modId] then
        return modRulesCache[modId];
    end

    local rules = copyRules(getModInfoRules(modId));
    local sr = mlosRules and mlosRules[modId];
    if sr then
        addAll(rules.loadAfter, sr.loadAfter);
        addAll(rules.loadBefore, sr.loadBefore);
    end

    modRulesCache[modId] = rules;
    return rules
end

function ModOrderRules.mustLoadBefore(modA, modB)
    if modA == modB then
        return false
    end

    local rulesA = ModOrderRules.getModRules(modA);
    local rulesB = ModOrderRules.getModRules(modB);

    if rulesB.require[modA] then return true end
    if rulesA.require[modB] then return false end

    if rulesB.loadAfter[modA] or rulesA.loadBefore[modB] then return true end
    if rulesA.loadAfter[modB] or rulesB.loadBefore[modA] then return false end

    return false
end

function ModOrderRules.insertOrdered(modList, modSet, modId)
    local minPos = 0;
    local maxPos = #modList + 1;

    for i, id in ipairs(modList) do
        if ModOrderRules.mustLoadBefore(id, modId) then
            if i > minPos then
                minPos = i;
            end
        end
        if ModOrderRules.mustLoadBefore(modId, id) then
            if i < maxPos then
                maxPos = i;
            end
        end
    end

    if minPos >= maxPos then
        local toMove = {};
        for i = #modList, maxPos, -1 do
            if ModOrderRules.mustLoadBefore(modList[i], modId) then
                table.insert(toMove, 1, table.remove(modList, i));
            end
        end

        for i, id in ipairs(toMove) do
            table.insert(modList, maxPos + i - 1, id);
        end
        maxPos = maxPos + #toMove;
    end

    table.insert(modList, maxPos, modId);
    modSet[modId] = true;
end

function ModOrderRules.resolve(collection, opts)
    opts = opts or {};

    local activeList = opts.activeMods or ActiveMods.getById("default");
    local incompatiblesCache = {};
    local closureCache = {};
    local protectedMods = ModListUtil.getProtectedModIDs(collection.ownerModID);

    local list = {};
    local listSet = {};
    local membersOrder = {};
    local membersSet = {};
    local keptOrder = {};
    local keptSet = {};
    local classification = {};

    local function addToMembers(modId)
        if not membersSet[modId] then
            membersSet[modId] = true;
            table.insert(membersOrder, modId);
        end
    end

    local function removeFromMembers(modId)
        removeFromOrdered(membersOrder, membersSet, modId);
    end

    local function keepMember(modId)
        classification[modId] = "kept";
        addToMembers(modId);
        table.insert(keptOrder, modId);
        keptSet[modId] = true;
    end

    local function skipMember(modId, reason)
        classification[modId] = reason;
        if reason == "skipped" and not collection:isOptional(modId) then
            removeFromMembers(modId);
        end
    end

    local function requiredByAnyKept(modId)
        for _, keptId in ipairs(keptOrder) do
            if collectRequireClosure(keptId, closureCache)[modId] then
                return true
            end
        end
        return false
    end

    local function cascadeRequires(modId)
        local lenient = opts.onlyActive == true or protectedMods[modId] == true;

        local pending = {};
        for depId in pairs(collectRequireClosure(modId, closureCache)) do
            if depId ~= modId and not listSet[depId] then
                table.insert(pending, depId);
            end
        end

        table.sort(pending, function(a, b)
            return ModOrderRules.mustLoadBefore(a, b)
        end);

        for _, depId in ipairs(pending) do
            if not listSet[depId] then
                local modInfo = getModInfoByID(depId);
                local activatable = modInfo ~= nil and modInfo:isAvailable() and not ModListData:getModErrors(depId);
                local hasConflict = false;
                if activatable then
                    for _, listId in ipairs(list) do
                        if conflictsWith(depId, listId, incompatiblesCache) then
                            hasConflict = true;
                            break;
                        end
                    end
                end

                if activatable and not hasConflict then
                    if opts.onlyActive and not activeList:isModActive(depId) then
                    else
                        ModOrderRules.insertOrdered(list, listSet, depId);
                    end
                elseif not lenient then
                    return false
                end
            end
        end
        return true
    end

    for _, modId in ipairs(collection.mods) do
        addToMembers(modId);
        local modInfo = getModInfoByID(modId);
        local isOpt = collection:isOptional(modId);

        if not modInfo then
            if isOpt then
                classification[modId] = "optionalMissing";
                removeFromMembers(modId);
            else
                classification[modId] = "missing";
            end
        elseif not activeList:isModActive(modId) and opts.onlyActive then
            skipMember(modId, "skipped");
        elseif protectedMods[modId] then
            local conflictsKeptProtected = false;
            for i = #keptOrder, 1, -1 do
                local keptId = keptOrder[i];
                if protectedMods[keptId] and conflictsWith(keptId, modId, incompatiblesCache) then
                    conflictsKeptProtected = true;
                    break;
                end
            end

            if conflictsKeptProtected then
                skipMember(modId, "skipped");
            else
                keepMember(modId);
                for i = #keptOrder, 1, -1 do
                    local keptId = keptOrder[i];
                    if keptId ~= modId and not protectedMods[keptId] and conflictsWith(keptId, modId, incompatiblesCache) then
                        table.remove(keptOrder, i);
                        keptSet[keptId] = nil;
                        skipMember(keptId, "skipped");
                    end
                end
            end
        else
            local isActive = activeList:isModActive(modId);
            local reason = nil;
            if isOpt and not isActive then
                reason = "skipped";
            elseif not isOpt and not isActive and (not modInfo:isAvailable() or ModListData:getModErrors(modId) ~= nil) then
                reason = "problematic";
            end

            if reason then
                skipMember(modId, reason);
            elseif opts.onlyActive then
                keepMember(modId);
            elseif conflictsWithProtected(modId, protectedMods, incompatiblesCache, closureCache) then
                skipMember(modId, "skipped");
            else
                local hasKeptConflict = false;
                for i = #keptOrder, 1, -1 do
                    if conflictsWith(keptOrder[i], modId, incompatiblesCache) then
                        hasKeptConflict = true;
                        break;
                    end
                end
                if hasKeptConflict then
                    skipMember(modId, "skipped");
                else
                    keepMember(modId);
                end
            end
        end
    end

    if not opts.onlyActive then
        local changed = true;
        while changed do
            changed = false;
            for i = #keptOrder, 1, -1 do
                local modId = keptOrder[i];
                local unsatisfied = false;
                for depId in pairs(collectRequireClosure(modId, closureCache)) do
                    if depId ~= modId and classification[depId] ~= nil and not keptSet[depId] then
                        unsatisfied = true;
                        break;
                    end
                end
                if unsatisfied then
                    table.remove(keptOrder, i);
                    keptSet[modId] = nil;
                    skipMember(modId, "skipped");
                    changed = true;
                end
            end
        end
    end

    local changed = true;
    while changed do
        changed = false;
        for i, modId in ipairs(keptOrder) do
            if not listSet[modId] then
                if cascadeRequires(modId) then
                    table.insert(list, modId);
                    listSet[modId] = true;
                else
                    table.remove(keptOrder, i);
                    keptSet[modId] = nil;
                    skipMember(modId, "skipped");
                    for j = #list, 1, -1 do
                        local listId = list[j];
                        if not keptSet[listId] and not requiredByAnyKept(listId) then
                            table.remove(list, j);
                            listSet[listId] = nil;
                        end
                    end
                    changed = true;
                    break;
                end
            end
        end
    end

    return {
        list = list,
        listSet = listSet,
        members = membersOrder,
        memberSet = membersSet,
        kept = keptOrder,
        classification = classification,
    }
end

function ModOrderRules.isMemberOrderValid(collection, activeArray)
    if not collection or type(collection.mods) ~= "table" then
        return true
    end

    local posMap = {};
    for i, modId in ipairs(collection.mods) do
        posMap[modId] = i;
    end

    local lastPos = 0;
    for i = 0, activeArray:size() - 1 do
        local pos = posMap[activeArray:get(i)];
        if pos then
            if pos < lastPos then
                return false
            end
            lastPos = pos;
        end
    end
    return true
end

function ModOrderRules.hasOrderConflict(modIDs)
    local posMap = {};
    for i, modId in ipairs(modIDs) do
        if getModInfoByID(modId) then
            posMap[modId] = i;
        end
    end

    for modId, i in pairs(posMap) do
        local rules = ModOrderRules.getModRules(modId);
        for parentId in pairs(rules.loadAfter) do
            local parentPos = posMap[parentId];
            if parentPos and parentPos > i then
                return true
            end
        end
        for childId in pairs(rules.loadBefore) do
            local childPos = posMap[childId];
            if childPos and childPos < i then
                return true
            end
        end
        for reqId in pairs(rules.require) do
            local reqPos = posMap[reqId];
            if reqPos and reqPos > i then
                return true
            end
        end
    end
    return false
end

return ModOrderRules