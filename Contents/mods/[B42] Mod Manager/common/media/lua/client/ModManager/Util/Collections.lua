if Collections then return Collections end

local ModListData = require("ModManager/Util/ModListData");
local ModListUtil = require("ModManager/Util/ModListUtil");
local ModOrderRules = require("ModManager/Util/ModOrderRules");
local RestartChecker = require("ModManager/System/RestartChecker");

local MOD_LIST_LIMIT = 8;

local DEFAULT_OPTIONS = {
    autoSort = true,
};

local CollectionOptions = {};
CollectionOptions.__index = CollectionOptions;

function CollectionOptions:new()
    local o = {};
    for key, value in pairs(DEFAULT_OPTIONS) do
        o[key] = value;
    end
    return setmetatable(o, CollectionOptions);
end

function CollectionOptions:set(key, value)
    if DEFAULT_OPTIONS[key] == nil then
        return self;
    end
    if value == nil then
        self[key] = DEFAULT_OPTIONS[key];
    else
        self[key] = value;
    end
    return self;
end

function CollectionOptions:get(key)
    return self[key]
end

local workshopLinks = setmetatable({}, { __mode = "k" });

local Collection = {};
Collection.__index = Collection;

function Collection:new(id, name, workshopID, modList, optionalSet, ownerModID, workshopItems)
    local o = {
        id = id,
        name = name,
        workshopID = workshopID,
        mods = modList,
        options = CollectionOptions:new(),
        optional = optionalSet,
        ownerModID = ownerModID,
        workshopItems = workshopItems,
        key = ownerModID .. "/" .. id,
    };
    return setmetatable(o, Collection)
end

function Collection:isOptional(modId)
    return self.optional[modId] == true
end

function Collection:getModWorkshopID(modId)
    local links = workshopLinks[self];
    return links and links[modId]
end

function Collection:hasWorkshopPage()
    return tonumber(self.workshopID) ~= 0
end

local Parser = {};
Parser.__index = Parser;

function Parser.new(content)
    if string.byte(content, 1) == 0xFEFF then
        content = string.sub(content, 2);
    end
    return setmetatable({ content = content, pos = 1 }, { __index = Parser })
end

function Parser:nextLine()
    if self.pos > #self.content then
        return nil
    end
    local newline = string.find(self.content, "[\r\n]", self.pos);
    local line;
    if newline then
        line = string.sub(self.content, self.pos, newline - 1);
        self.pos = newline + 1;
    else
        line = string.sub(self.content, self.pos);
        self.pos = #self.content + 1;
    end
    return line
end

local KNOWN_KEYS = {
    DisplayName = true,
    WorkshopID = true,
    AutoSort = true,
    Mods = true,
    Optional = true,
};

local function buildModSet(modList)
    local modSet = {};
    for _, id in ipairs(modList) do
        modSet[id] = true;
    end
    return modSet
end

local function splitModEntry(entry)
    local modId, workshopId = string.match(entry, "^(.+)%[(%d+)%]$");
    if not modId then
        return entry, nil
    end
    if workshopId == "0" then
        return modId, nil
    end
    return modId, workshopId
end

local function isItemInstalled(workshopId)
    local itemIDs = getSteamWorkshopItemIDs();
    if not itemIDs then
        return false
    end
    for i = 0, itemIDs:size() - 1 do
        if itemIDs:get(i) == workshopId then
            return true
        end
    end
    return false
end

local function parseModsList(modsText)
    local list = {};
    local workshopItems = {};
    local workshopIds = {};
    local seen = {};
    local seenItems = {};
    for _, entry in ipairs(ModListUtil.splitModIDs(modsText)) do
        local modId, workshopId = splitModEntry(entry);
        local stale = workshopId and not getModInfoByID(modId) and isItemInstalled(workshopId);
        if not stale then
            if not seen[modId] then
                seen[modId] = true;
                workshopIds[modId] = workshopId;
                table.insert(list, modId);
                if workshopId and not seenItems[workshopId] then
                    seenItems[workshopId] = true;
                    table.insert(workshopItems, workshopId);
                end
            elseif workshopId and workshopId ~= workshopIds[modId] then
                if workshopIds[modId] then
                    return nil, nil, nil, "Mods lists \"" .. modId .. "\" with two different workshop ids"
                end
                workshopIds[modId] = workshopId;
                if not seenItems[workshopId] then
                    seenItems[workshopId] = true;
                    table.insert(workshopItems, workshopId);
                end
            end
        end
    end
    return list, workshopItems, workshopIds
end

local function stripOptionalRequires(optionalSet, mandatoryIds)
    local closure = ModListUtil.getRequiredMods(mandatoryIds, function(id)
        return optionalSet[id] == true;
    end);
    for id in pairs(closure) do
        optionalSet[id] = nil;
    end
end

local function describeCollectionIdProblem(collectionId)
    if type(collectionId) ~= "string" or collectionId == "" then
        return "it is empty"
    end
    local forbidden = {};
    local previousIsSeparator = false;
    local hasRepeatedSeparator = false;
    for i = 1, #collectionId do
        local character = string.sub(collectionId, i, i);
        local isSeparator = character == "_" or character == "." or character == "-";
        local byte = string.byte(character);
        local isAlphanumeric = (byte >= 65 and byte <= 90) or (byte >= 97 and byte <= 122) or (byte >= 48 and byte <= 57);
        if not isSeparator and not isAlphanumeric and not forbidden[character] then
            forbidden[character] = true;
        end
        hasRepeatedSeparator = hasRepeatedSeparator or (isSeparator and previousIsSeparator);
        previousIsSeparator = isSeparator;
    end
    local list = {};
    for character in pairs(forbidden) do
        table.insert(list, character);
    end
    if #list > 0 then
        return "remove \"" .. table.concat(list) .. "\"; only A-Z, a-z, 0-9 and the separators _ . - are allowed"
    end
    local first = string.sub(collectionId, 1, 1);
    if first == "_" or first == "." or first == "-" then
        return "it starts with \"" .. first .. "\"; it must start with A-Z, a-z or 0-9"
    end
    if hasRepeatedSeparator then
        return "it has separators next to each other; put A-Z, a-z or 0-9 between every two of _ . -"
    end
    return nil
end

local function isDigits(value)
    if type(value) ~= "string" or value == "" then
        return false
    end
    for i = 1, #value do
        local byte = string.byte(value, i);
        if byte < 48 or byte > 57 then
            return false
        end
    end
    return true
end

local collections = {};

Collections = {};

function Collections.parseFile(content)
    local values = {};
    local seen = {};
    local parser = Parser.new(content);
    while true do
        local line = parser:nextLine();
        if not line then
            break
        end
        line = luautils.trim(line);
        if line ~= "" and string.sub(line, 1, 1) ~= "#" then
            local eq = string.find(line, "=", 1, true);
            if not eq then
                return nil, "malformed line: " .. line
            end
            local key = luautils.trim(string.sub(line, 1, eq - 1));
            if key == "" then
                return nil, "malformed line: " .. line
            end
            if seen[key] then
                return nil, "duplicate key: " .. key
            end
            seen[key] = true;
            if KNOWN_KEYS[key] then
                values[key] = luautils.trim(string.sub(line, eq + 1));
            end
        end
    end
    return values
end

function Collections.register(collectionId, values, ownerModID)
    local idProblem = describeCollectionIdProblem(collectionId);
    if idProblem then
        return nil, idProblem
    end

    local key = ownerModID .. "/" .. collectionId;
    local existing = collections[key];
    if existing then
        return existing
    end

    local name = values.DisplayName;
    if name == nil or name == "" then
        return nil, "DisplayName is missing"
    end

    local workshopID = values.WorkshopID;
    if not isDigits(workshopID) then
        return nil, "WorkshopID must be digits only"
    end

    local modsText = values.Mods;
    if modsText == nil or modsText == "" then
        return nil, "Mods is missing"
    end

    local modList, workshopItems, modWorkshopIds, modsProblem = parseModsList(modsText);
    if not modList then
        return nil, modsProblem
    end
    local modSet = buildModSet(modList);
    if not modSet["ModManager"] then
        return nil, "Mods must contain ModManager"
    end
    if not modSet[ownerModID] then
        return nil, "Mods must contain the owner mod " .. ownerModID
    end

    local protectedMods = ModListUtil.getProtectedModIDs(ownerModID);
    for requiredId in pairs(protectedMods) do
        if not modSet[requiredId] then
            ModOrderRules.insertOrdered(modList, modSet, requiredId);
        end
    end

    local optionalSet = {};
    for _, entry in ipairs(ModListUtil.splitModIDs(values.Optional)) do
        local id = splitModEntry(entry);
        if modSet[id] then
            optionalSet[id] = true;
        end
    end

    for requiredId in pairs(protectedMods) do
        optionalSet[requiredId] = nil;
    end

    local mandatoryIds = {};
    for _, modId in ipairs(modList) do
        if not optionalSet[modId] then
            table.insert(mandatoryIds, modId);
        end
    end
    stripOptionalRequires(optionalSet, mandatoryIds);

    local collection = Collection:new(collectionId, name, workshopID, modList, optionalSet, ownerModID, workshopItems);
    workshopLinks[collection] = modWorkshopIds;
    if string.lower(values.AutoSort or "") == "false" then
        collection.options:set("autoSort", false);
    end
    collections[key] = collection;
    return collection
end

function Collections.getAll()
    local list = {};
    for _, collection in pairs(collections) do
        table.insert(list, collection);
    end
    table.sort(list, function(a, b)
        if a.name ~= b.name then
            return a.name < b.name;
        end
        return a.key < b.key;
    end);
    return list;
end

function Collections.getCollection(key)
    return collections[key]
end

local function getCollectionId(filename)
    if string.sub(string.lower(filename), -4) ~= ".ini" then
        return nil
    end
    return string.sub(filename, 1, -5)
end

local function readFile(modID, filename)
    local reader = getModFileReader(modID, "workshop/collections/" .. filename);
    if not reader then
        return nil
    end
    local lines = {};
    local line = reader:readLine();
    while line do
        table.insert(lines, line);
        line = reader:readLine();
    end
    reader:close();
    if #lines == 0 then
        return nil
    end
    return table.concat(lines, "\n")
end

local function scanFile(modID, filename, collectionId)
    if string.lower(collectionId) == "example" then
        return
    end

    local content = readFile(modID, filename);
    if not content then
        return
    end

    local values, parseReason = Collections.parseFile(content);
    if not values then
        DebugType.Mod:error("collection file %s in mod %s rejected: %s", filename, modID, parseReason);
        return
    end

    local collection, registerReason = Collections.register(collectionId, values, modID);
    if not collection then
        DebugType.Mod:error("collection file %s in mod %s rejected: %s", filename, modID, registerReason);
    end
end

local function scanCollections(modID)
    local ok, files = pcall(listFilesInModDirectory, modID, "workshop/collections");
    if not ok or not files or files:size() == 0 then
        return
    end

    local seenIds = {};
    for i = 0, files:size() - 1 do
        local filename = files:get(i);
        local collectionId = getCollectionId(filename);
        if collectionId and not seenIds[collectionId] then
            seenIds[collectionId] = true;
            scanFile(modID, filename, collectionId);
        end
    end
end

local function scanMods()
    for _, modDir in ipairs(getModDirectoryTable()) do
        local modInfo = getModInfo(modDir);
        local modID = modInfo and modInfo:getId();
        if modID then
            scanCollections(modID)
        end
    end
end

Collections.PULSE_PERIOD_MS = 280;
Collections.PULSE_ALPHA_MIN = 0.05;
Collections.PULSE_ALPHA_SPAN = 0.35;
Collections.PULSE_COLOR = {r=0.3, g=0.3, b=0.3};
Collections.MOD_LIST_LIMIT = MOD_LIST_LIMIT;

local function getModDisplayName(modId)
    local modInfo = getModInfoByID(modId);
    local name = modInfo and modInfo:getName();
    return (name and name ~= "") and name or modId
end

local function getExtraModNames(collection, activeMods, resolved)
    local extraMods = {};
    local modArray = activeMods:getMods();
    local protectedMods = ModListUtil.getProtectedModIDs(collection.ownerModID);
    for i = 0, modArray:size() - 1 do
        local modId = modArray:get(i);
        if Collections.isExtraMod(modId, activeMods, resolved, protectedMods) then
            table.insert(extraMods, getModDisplayName(modId));
        end
    end
    return extraMods
end

local function formatActionHint(action, showShortcut)
    local hint = " <RGB:0.6,0.6,0.6> " .. getText("IGUI_mouse_btn_0") .. ": " .. action;
    if showShortcut then
        return " <RGB:0.6,0.6,0.6> " .. getText("IGUI_Key_LSHIFT") .. " + " .. hint
    end
    return hint
end

function Collections.getMissingState(collection, resolved)
    local hasPage = collection:hasWorkshopPage();
    local missingMods = {};
    local linkedItems = {};
    for _, modId in ipairs(collection.mods) do
        if resolved.classification[modId] == "missing" then
            local workshopId = collection:getModWorkshopID(modId);
            if workshopId then
                linkedItems[workshopId] = true;
                table.insert(missingMods, modId);
            elseif hasPage then
                table.insert(missingMods, modId);
            end
        end
    end
    if #missingMods == 0 then
        return nil
    end

    local itemCount = 0;
    for _ in pairs(linkedItems) do
        itemCount = itemCount + 1;
    end
    local opensWindow = itemCount > 0 and (not hasPage or itemCount <= MOD_LIST_LIMIT);

    return {
        color = {r=0.2, g=0.8, b=0.2},
        missingMods = missingMods,
        opensWindow = opensWindow,
        header = getText("UI_mainscreen_updateAvailable_tooltip"),
        action = getText(opensWindow and "UI_mainscreen_showMissingMods_tooltip" or "UI_mainscreen_openCollectionPage_tooltip"),
        collection = collection,
    }
end

function Collections.isExtraMod(modId, activeMods, resolved, protectedMods)
    return activeMods:isModActive(modId) and not resolved.listSet[modId] and not protectedMods[modId]
end

function Collections.getStates(collection, activeMods, resolved)
    if not collection then
        return {}
    end

    activeMods = activeMods or ActiveMods.getById("default");
    resolved = resolved or ModOrderRules.resolve(collection, { activeMods = activeMods });

    local modArray = activeMods:getMods();

    local states = {};

    local extraMods = getExtraModNames(collection, activeMods, resolved);
    if #extraMods > 0 then
        table.insert(states, {
            color = {r=0.9, g=0.2, b=0.2},
            extraMods = extraMods,
            header = getText("UI_mainscreen_extraModsEnabled_tooltip"),
            action = getText("UI_mainscreen_disableExtraMods_tooltip"),
            collection = collection,
        });
    end

    if not collection.options:get("autoSort") and not ModOrderRules.hasOrderConflict(collection.mods) and not ModOrderRules.isMemberOrderValid(collection, modArray) then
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

    local missingState = Collections.getMissingState(collection, resolved);
    if missingState then
        table.insert(states, missingState);
    end

    return states
end

function Collections.getTooltip(states, showShortcut)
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
            local shownCount = math.min(#list, MOD_LIST_LIMIT);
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

function Collections.getExtrasTooltip(collection, activeMods, resolved)
    if not collection then
        return nil
    end

    activeMods = activeMods or ActiveMods.getById("default");
    resolved = resolved or ModOrderRules.resolve(collection, { activeMods = activeMods });

    local extraMods = getExtraModNames(collection, activeMods, resolved);
    if #extraMods == 0 then
        return nil
    end

    local lines = { getText("UI_modselector_disableExtraMods_tooltip") };
    local shownCount = math.min(#extraMods, MOD_LIST_LIMIT);
    for j = 1, shownCount do
        table.insert(lines, " <RGB:0.9,0.2,0.2> - " .. extraMods[j]);
    end
    if #extraMods > shownCount then
        table.insert(lines, " <RGB:0.6,0.6,0.6> " .. getText("UI_mainscreen_hiddenMissingCount_tooltip", #extraMods - shownCount));
    end

    return table.concat(lines, "\n")
end

function Collections.getActiveCollection()
    local currentKey = ModListData.data.collection;
    return currentKey and Collections.getCollection(currentKey)
end

function Collections.applyCollectionOrder(collection, activeMods)
    local resolved = ModOrderRules.resolve(collection, { activeMods = activeMods });
    local sortedModIDs = ModSelector.Model:getCollectionFinalOrder(collection, resolved.list);

    local modArray = activeMods:getMods();
    modArray:clear();
    for _, modId in ipairs(sortedModIDs) do
        modArray:add(modId);
    end
end

function Collections.applyCollection(collection)
    local defaultMods = ActiveMods.getById("default");
    Collections.applyCollectionOrder(collection, defaultMods);

    ActiveMods.getById("currentGame"):copyFrom(defaultMods);

    saveModsFile();
    RestartChecker:ResetLua("default", "modsChanged");
end

if not isClient() then
    scanMods();
end

return Collections