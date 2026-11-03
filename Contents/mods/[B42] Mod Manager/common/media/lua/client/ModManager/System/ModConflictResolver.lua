if isClient() then return; end

require "ISUI/ISPanel";

local ModListUtil = require("ModManager/Utils/ModListUtil");

local ModConflictOverlay = ISPanel:derive("ModConflictOverlay");

function ModConflictOverlay:new()
    local o = ISPanel:new(0, 0, getCore():getScreenWidth(), getCore():getScreenHeight());
    setmetatable(o, self);
    self.__index = self;
    o.background = false;
    o.backgroundColor = {r = 0, g = 0, b = 0, a = 0.5};
    o.borderColor = {r = 0.4, g = 0.4, b = 0.4, a = 1.0};
    o.anchorRight = true;
    o.anchorBottom = true;
    ModConflictOverlay.instance = o;
    return o
end

function ModConflictOverlay:prerender()
    self:drawRect(0, 0, self.width, self.height, self.backgroundColor.a, self.backgroundColor.r, self.backgroundColor.g, self.backgroundColor.b);
end

function ModConflictOverlay:render()
    local text = getText("UI_modconflict_resolving");
    local stringWidth = getTextManager():MeasureStringX(UIFont.Small, text);
    local textHeight = getTextManager():MeasureStringY(UIFont.Small, text);

    local boxWidth = stringWidth + 40;
    local boxHeight = textHeight + 40;
    local boxX = (self.width - boxWidth) / 2;
    local boxY = (self.height - boxHeight) / 2;

    self:drawRect(boxX, boxY, boxWidth, boxHeight, 1.0, 0, 0, 0);
    self:drawRectBorder(boxX, boxY, boxWidth, boxHeight, self.borderColor.a, self.borderColor.r, self.borderColor.g, self.borderColor.b);

    self:drawText(text, (self.width - stringWidth) / 2, (self.height - textHeight) / 2, 1.0, 1.0, 1.0, 1.0, UIFont.Small);
end

local function showResolvingOverlay()
    UIManager.clearArrays();
    if MainScreen.instance then
        MainScreen.instance:setVisible(false);
    end

    local overlay = ModConflictOverlay:new();
    overlay:addToUIManager();
    return overlay;
end

local function trim(s)
    local trimmed = s and s:match("^%s*(.-)%s*$");
    return (trimmed and trimmed ~= "") and trimmed or nil;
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
                    local reqId = trim(req:get(i));
                    if reqId then
                        dependents[reqId] = dependents[reqId] or {};
                        dependents[reqId][modId] = true;
                    end
                end
            end

            local inc = modInfo:getIncompatible();
            if inc then
                for i = 0, inc:size() - 1 do
                    local otherId = trim(inc:get(i));
                    if otherId and otherId ~= modId and activeSet[otherId] then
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
    local hasRemovals = false;

    local function markForRemoval(targetId)
        local stack = { targetId };
        while #stack > 0 do
            local current = table.remove(stack);
            if activeSet[current] and not toRemove[current] then
                toRemove[current] = true;
                hasRemovals = true;
                local deps = dependents[current];
                if deps then
                    for childId in pairs(deps) do
                        table.insert(stack, childId);
                    end
                end
            end
        end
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

local resolvingStage = 0;

local function onFETick()
    if resolvingStage == 0 then
        local hasConflicts = disableConflictingMods();
        if hasConflicts then
            resolvingStage = 1;
            showResolvingOverlay();
        else
            Events.OnFETick.Remove(onFETick);
        end
    elseif resolvingStage == 1 then
        Events.OnFETick.Remove(onFETick);
        getCore():ResetLua("default", "IncompatibleModsDisabled");
    end
end

Events.OnFETick.Add(onFETick);