if isServer() then return end

local ModListUtil = require("ModManager/Util/ModListUtil");
local ModOrderRules = require("ModManager/Util/ModOrderRules");

MAPI = {};
MAPI.Collections = {};

local splitMods = ModListUtil.splitModIDs;

local collections = {};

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

local Collection = {};
Collection.__index = Collection;

function Collection:new(name, workshopID, modList, optionalSet, ownerModID)
    local o = {
        name = name,
        workshopID = tostring(workshopID),
        mods = modList,
        options = CollectionOptions:new(),
        optional = optionalSet,
        ownerModID = ownerModID,
        key = ownerModID .. "/" .. name,
    };
    return setmetatable(o, Collection);
end

function Collection:isOptional(modId)
    return self.optional[modId] == true
end

local function detectCallerModID()
    local coro = getCurrentCoroutine();
    local top = getCallframeTop(coro);

    local callerPath = nil;
    for i = top - 1, 0, -1 do
        local cf = getCoroutineCallframeStack(coro, i);
        local fn = getFilenameOfCallframe(cf);
        if fn and not fn:find("ModManager/API.lua", 1, true) and not fn:find("ZLib/Util/Functions.lua", 1, true) then
            callerPath = fn:gsub("\\", "/");
            break;
        end
    end
    if not callerPath then return nil end

    local bestMatchId = nil;
    local longestDirLen = 0;
    for _, dir in ipairs(getModDirectoryTable()) do
        local normDir = dir:gsub("\\", "/");
        if #normDir > longestDirLen and callerPath:find(normDir, 1, true) then
            local info = getModInfo(dir);
            if info then
                longestDirLen = #normDir;
                bestMatchId = info:getId();
            end
        end
    end

    return bestMatchId;
end

local function buildModSet(modList)
    local modSet = {};
    for _, id in ipairs(modList) do
        modSet[id] = true;
    end
    return modSet
end

local function stripOptionalRequires(optionalSet, mandatoryIds)
    local closure = ModListUtil.getRequiredMods(mandatoryIds, function(id)
        return optionalSet[id] == true;
    end);
    for id in pairs(closure) do
        optionalSet[id] = nil;
    end
end

function MAPI.Collections:create(name, workshopID, mods, optional)
    if type(name) ~= "string" or name == "" or not workshopID or type(mods) ~= "string" then
        return nil;
    end

    local ownerModID = detectCallerModID();
    if not ownerModID then
        return nil;
    end

    local existing = collections[ownerModID .. "/" .. name];
    if existing then
        return existing;
    end

    local modList = splitMods(mods);
    local modSet = buildModSet(modList);

    if not modSet["ModManager"] then
        return nil;
    end

    local protectedMods = ModListUtil.getProtectedModIDs(ownerModID);
    for requiredId in pairs(protectedMods) do
        if not modSet[requiredId] then
            ModOrderRules.insertOrdered(modList, modSet, requiredId);
        end
    end

    local optionalSet = {};
    if type(optional) == "string" then
        for _, id in ipairs(splitMods(optional)) do
            if modSet[id] then
                optionalSet[id] = true;
            end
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

    local collection = Collection:new(name, workshopID, modList, optionalSet, ownerModID);
    collections[collection.key] = collection;
    return collection;
end

function MAPI.Collections:get(key)
    if not key then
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
    return collections[key]
end