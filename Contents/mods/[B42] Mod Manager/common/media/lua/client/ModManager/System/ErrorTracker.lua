local ModListData = require("ModManager/Util/ModListData");

local ErrorTracker = {};

local isDirty = false;
local lastErrorCount = 0;
local lastSaveTime = 0;

local SAVE_INTERVAL_MS = 3000;
local MAX_ERRORS_PER_LOCATION = 1000;
local MAX_UNIQUE_ERRORS_PER_MOD = 8;

local modNameLookup = {};
for _, dir in ipairs(getModDirectoryTable()) do
    local info = getModInfo(dir);
    if info then
        modNameLookup[info:getName()] = info:getId();
    end
end

local function extractModAndLocation(errorStr)
    for line in errorStr:gmatch("[^\r\n]+") do
        if line:find("Lua(Vanilla).", 1, true) then
            return nil
        end
        local modName = line:match("Lua%(%(MOD:(.-)%)%)%.");
        if modName and not line:find(")).dispatcher(Functions.lua:", 1, true) then
            local location = line:match("([%w_.-]+%.lua:%d+)");
            if location then
                return modName, location;
            end
        end
    end
end

local function recordError(modID, location)
    local workshopInfo = ModListData:getModWorkshopInfo(modID);
    if not workshopInfo or not workshopInfo.workshopID or workshopInfo.workshopID == 0 then
        return;
    end

    local modErrors = ModListData:getModErrors(modID);
    if not modErrors then
        modErrors = {};
        ModListData.errorsData[modID] = modErrors;
    end

    local nowMs = getTimestampMs();
    local errorEntry = modErrors[location];
    if errorEntry then
        if errorEntry.count < MAX_ERRORS_PER_LOCATION then
            errorEntry.count = errorEntry.count + 1;
        end
        errorEntry.timestamp = nowMs;
        isDirty = true;
        return;
    end

    local count = 0;
    local oldestKey = nil;
    local oldestSeen = math.huge;

    for key, entry in pairs(modErrors) do
        count = count + 1;
        local seen = entry.timestamp or 0;
        if seen < oldestSeen then
            oldestSeen = seen;
            oldestKey = key;
        end
    end

    if count >= MAX_UNIQUE_ERRORS_PER_MOD and oldestKey then
        modErrors[oldestKey] = nil;
    end

    modErrors[location] = {
        count = 1,
        timestamp = nowMs,
    };
    isDirty = true;
end

local function flushSave()
    if not isDirty then return end
    lastSaveTime = getTimestampMs();
    if ModListData:save("errors") then
        isDirty = false;
    end
end

local function processNewErrors()
    local totalErrors = getLuaDebuggerErrorCount();
    if totalErrors > lastErrorCount then
        local delta = totalErrors - lastErrorCount;
        lastErrorCount = totalErrors;

        local errors = getLuaDebuggerErrors();
        local size = errors:size();
        local startIndex = math.max(0, size - delta);

        for i = startIndex, size - 1 do
            local modName, location = extractModAndLocation(errors:get(i));
            local modID = modName and modNameLookup[modName];
            if modID then
                recordError(modID, location);
            end
        end
    end

    if isDirty and (getTimestampMs() - lastSaveTime >= SAVE_INTERVAL_MS) then
        flushSave();
    end
end

function ErrorTracker.getMaxUniqueErrors()
    return MAX_UNIQUE_ERRORS_PER_MOD
end

Events.OnFETick.Add(processNewErrors);
Events.OnTickEvenPaused.Add(processNewErrors);
Events.OnMainMenuEnter.Add(flushSave);

return ErrorTracker