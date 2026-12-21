if isServer() then return end

local DATA_VERSION = 3;

local ModListData = {};

local function quoteStr(s)
    return string.format("%q", tostring(s or ""))
end

local function isFiniteNumber(v)
    return type(v) == "number" and v > -math.huge and v < math.huge;
end

local stores = {
    prefs = {
        filename = "ModListData.ini",
        getMods = function() return ModListData.data and ModListData.data.mods end,
        normalize = function(modData)
            if type(modData) ~= "table" or not isFiniteNumber(modData.index) then
                return nil
            end
            return {
                index = modData.index,
                category = type(modData.category) == "string" and modData.category or nil,
                hidden = modData.hidden == true,
            };
        end,
        writeHeader = function(content)
            local collection = ModListData.data and ModListData.data.collection;
            if type(collection) ~= "string" then
                collection = nil;
            end
            table.insert(content, "    collection = " .. (collection == nil and "nil" or quoteStr(collection)) .. ",\r\n");
        end,
        writeEntry = function(entryContent, modID, modData)
            table.insert(entryContent, "        [" .. quoteStr(modID) .. "] = {\r\n");
            table.insert(entryContent, "            index = " .. tostring(modData.index) .. ",\r\n");
            if modData.category ~= nil then
                table.insert(entryContent, "            category = " .. quoteStr(modData.category) .. ",\r\n");
            end
            if modData.hidden == true then
                table.insert(entryContent, "            hidden = true,\r\n");
            end
            table.insert(entryContent, "        },\r\n");
        end,
    },
    workshop = {
        filename = "WorkshopData.ini",
        getMods = function() return ModListData.workshopData end,
        normalize = function(wsData)
            if type(wsData) ~= "table" or not isFiniteNumber(wsData.workshopID) then
                return nil
            end
            return {
                workshopID = wsData.workshopID,
                lastUpdate = isFiniteNumber(wsData.lastUpdate) and wsData.lastUpdate or 0,
                state = type(wsData.state) == "string" and wsData.state or "",
            };
        end,
        writeEntry = function(entryContent, modID, wsData)
            table.insert(entryContent, "        [" .. quoteStr(modID) .. "] = {\r\n");
            table.insert(entryContent, "            workshopID = " .. string.format("%.0f", wsData.workshopID) .. ",\r\n");
            table.insert(entryContent, "            lastUpdate = " .. string.format("%.0f", wsData.lastUpdate) .. ",\r\n");
            table.insert(entryContent, "            state = " .. quoteStr(wsData.state) .. ",\r\n");
            table.insert(entryContent, "        },\r\n");
        end,
    },
    alerts = {
        filename = "Misc/Alerts.txt",
        getMods = function() return ModListData.alertsData end,
        normalize = function(alertData)
            if type(alertData) ~= "table" then
                return nil
            end
            return { seen = alertData.seen == true };
        end,
        writeEntry = function(entryContent, modID, alertData)
            table.insert(entryContent, "        [" .. quoteStr(modID) .. "] = {\r\n");
            table.insert(entryContent, "            seen = " .. tostring(alertData.seen) .. ",\r\n");
            table.insert(entryContent, "        },\r\n");
        end,
    },
    collections = {
        filename = "Misc/Collections.txt",
        getMods = function() return ModListData.collectionsData end,
        normalize = function(collections)
            if type(collections) ~= "table" then
                return nil
            end
            local result = {};
            for name, entry in pairs(collections) do
                if type(name) == "string" and type(entry) == "table" then
                    result[name] = { seen = entry.seen == true };
                end
            end
            return result
        end,
        writeEntry = function(entryContent, ownerModID, collections)
            table.insert(entryContent, "        [" .. quoteStr(ownerModID) .. "] = {\r\n");
            local names = {};
            for name in pairs(collections) do
                table.insert(names, name);
            end
            table.sort(names);
            for _, name in ipairs(names) do
                table.insert(entryContent, "            [" .. quoteStr(name) .. "] = {\r\n");
                table.insert(entryContent, "                seen = " .. tostring(collections[name].seen) .. ",\r\n");
                table.insert(entryContent, "            },\r\n");
            end
            table.insert(entryContent, "        },\r\n");
        end,
    },
    errors = {
        filename = "Misc/Errors.txt",
        getMods = function() return ModListData.errorsData end,
        normalize = function(modErrors)
            if type(modErrors) ~= "table" then
                return nil
            end
            local result = {};
            for errKey, errData in pairs(modErrors) do
                if type(errKey) == "string" and type(errData) == "table" then
                    result[errKey] = {
                        count = isFiniteNumber(errData.count) and errData.count or 1,
                        timestamp = isFiniteNumber(errData.timestamp) and errData.timestamp or 0,
                    };
                end
            end
            return result
        end,
        writeEntry = function(entryContent, modID, modErrors)
            table.insert(entryContent, "        [" .. quoteStr(modID) .. "] = {\r\n");
            local sortedErrors = {};
            for errKey, errData in pairs(modErrors) do
                table.insert(sortedErrors, {
                    key = errKey,
                    count = errData.count,
                    timestamp = errData.timestamp,
                });
            end
            table.sort(sortedErrors, function(a, b) return a.timestamp < b.timestamp end);
            for _, err in ipairs(sortedErrors) do
                table.insert(entryContent, "            [" .. quoteStr(err.key) .. "] = {\r\n");
                table.insert(entryContent, "                count = " .. tostring(err.count) .. ",\r\n");
                table.insert(entryContent, "                timestamp = " .. string.format("%.0f", err.timestamp) .. ",\r\n");
                table.insert(entryContent, "            },\r\n");
            end
            table.insert(entryContent, "        },\r\n");
        end,
    },
}

-- loadstring/loadstream were removed in build 42.20.4 for security reasons,
-- so the saved file (a Lua table literal) is parsed with a hand-written parser.
local Parser = {};

function Parser.new(content)
    return setmetatable({ content = content, pos = 1 }, { __index = Parser })
end

function Parser:skipWhitespace()
    while self.pos <= #self.content do
        local c = self.content:sub(self.pos, self.pos);
        if c == " " or c == "\t" or c == "\r" or c == "\n" or c == "," then
            self.pos = self.pos + 1;
        elseif c == "-" and self.content:sub(self.pos + 1, self.pos + 1) == "-" then
            local newline = self.content:find("[\r\n]", self.pos + 2);
            self.pos = newline and (newline + 1) or (#self.content + 1);
        else
            break;
        end
    end
end

function Parser:peek()
    self:skipWhitespace();
    return self.content:sub(self.pos, self.pos)
end

function Parser:expect(c)
    if self:peek() ~= c then
        error("expected '" .. c .. "' at position " .. self.pos);
    end
    self.pos = self.pos + 1;
end

function Parser:parseString()
    self:expect('"');
    local result = {};
    while self.pos <= #self.content do
        local c = self.content:sub(self.pos, self.pos);
        self.pos = self.pos + 1;
        if c == '"' then
            return table.concat(result)
        elseif c == "\\" then
            local esc = self.content:sub(self.pos, self.pos);
            self.pos = self.pos + 1;
            if esc == "n" then
                result[#result + 1] = "\n";
            elseif esc == "t" then
                result[#result + 1] = "\t";
            elseif esc == "r" then
                result[#result + 1] = "\r";
            elseif esc == "a" then
                result[#result + 1] = "\a";
            elseif esc == "b" then
                result[#result + 1] = "\b";
            elseif esc == "f" then
                result[#result + 1] = "\f";
            elseif esc == "v" then
                result[#result + 1] = "\v";
            elseif esc == '"' then
                result[#result + 1] = '"';
            elseif esc == "\\" then
                result[#result + 1] = "\\";
            elseif esc:match("%d") then
                local digits = esc;
                while #digits < 3 and self.content:sub(self.pos, self.pos):match("%d") do
                    digits = digits .. self.content:sub(self.pos, self.pos);
                    self.pos = self.pos + 1;
                end
                result[#result + 1] = string.char(tonumber(digits) or 0);
            elseif esc == "z" then
                while self.pos <= #self.content and self.content:sub(self.pos, self.pos):match("%s") do
                    self.pos = self.pos + 1;
                end
            else
                result[#result + 1] = esc;
            end
        else
            result[#result + 1] = c;
        end
    end
    error("unterminated string");
end

function Parser:parseValue()
    local c = self:peek();
    if c == "{" then
        return self:parseTable()
    elseif c == '"' then
        return self:parseString()
    else
        local word = self.content:match("^[%+%-]?%d+%.?%d*[eE]?[+-]?%d*", self.pos);
        if word and word ~= "" then
            self.pos = self.pos + #word;
            return tonumber(word)
        end
        word = self.content:match("^[a-zA-Z_][%w_]*", self.pos);
        if not word then
            error("unexpected character at position " .. self.pos);
        end
        self.pos = self.pos + #word;
        if word == "true" then return true end
        if word == "false" then return false end
        if word == "nil" then return nil end
        error("unknown identifier '" .. word .. "'");
    end
end

function Parser:parseTable()
    self:expect("{");
    local result = {};
    while self.pos <= #self.content do
        local c = self:peek();
        if c == "}" then
            self.pos = self.pos + 1;
            return result
        end
        local key;
        if c == "[" then
            self.pos = self.pos + 1;
            key = self:parseValue();
            self:expect("]");
            self:expect("=");
        else
            local word = self.content:match("^[a-zA-Z_][%w_]*", self.pos);
            if not word then
                error("expected key at position " .. self.pos);
            end
            self.pos = self.pos + #word;
            key = word;
            self:expect("=");
        end
        ---@diagnostic disable-next-line: need-check-nil
        result[key] = self:parseValue();
    end
    error("unterminated table");
end

local function tryParseContent(content)
    local startPos = content:find("return");
    if not startPos then return nil end

    local parser = Parser.new(content:sub(startPos + 6));
    local success, res = pcall(function()
        return parser:parseValue()
    end);
    if success and type(res) == "table" then
        return res
    end
    return nil
end

local function readFileContent(filename)
    local reader = getModStorage():reader(filename);
    if not reader then return nil end

    local lines = {};
    local line = reader:readLine();
    while line do
        lines[#lines + 1] = line;
        line = reader:readLine();
    end
    reader:close();

    if #lines == 0 then return nil end
    return table.concat(lines, "\n")
end

local function readStore(storeName)
    local store = stores[storeName];
    local rawContent = readFileContent(store.filename);

    if rawContent then
        local res = tryParseContent(rawContent);
        if res then
            return res
        end
    end

    local legacyContent = readFileContent("ModManager/" .. store.filename);
    if legacyContent then
        local legacyRes = tryParseContent(legacyContent);
        if legacyRes then
            return legacyRes
        end
    end

    return nil
end

local function compareModsByOrder(a, b)
    if a.index ~= b.index then return a.index < b.index end
    return a.modID < b.modID
end

local function serializeStore(store)
    local content = {};
    table.insert(content, "return {\r\n");
    table.insert(content, "    version = " .. tostring(DATA_VERSION) .. ",\r\n");
    if store.writeHeader then
        store.writeHeader(content);
    end

    local mods = store.getMods() or {};
    local prefsMods = ModListData.data and ModListData.data.mods or {};
    local entries = {};
    for modID in pairs(mods) do
        if type(modID) == "string" then
            local modData = prefsMods[modID];
            local index = type(modData) == "table" and isFiniteNumber(modData.index) and modData.index or math.huge;
            entries[#entries + 1] = { modID = modID, index = index };
        end
    end
    table.sort(entries, compareModsByOrder);

    table.insert(content, "    mods = {\r\n");
    for _, entry in ipairs(entries) do
        local normalized = store.normalize(mods[entry.modID]);
        if normalized then
            store.writeEntry(content, entry.modID, normalized);
        end
    end
    table.insert(content, "    },\r\n");

    table.insert(content, "}\r\n");
    return content
end

function ModListData:save(storeName)
    if storeName == nil then
        local allWritten = true;
        for _, name in ipairs({ "workshop", "alerts", "collections", "errors", "prefs" }) do
            if not self:save(name) then
                allWritten = false;
            end
        end
        return allWritten
    end

    local store = stores[storeName];
    local contentStr = table.concat(serializeStore(store));

    local mainWriter = getModStorage():writer(store.filename);
    if not mainWriter then
        print("ModListData: failed to open " .. store.filename .. " for writing");
        return false
    end
    mainWriter:write(contentStr);
    mainWriter:close();

    return true
end

function ModListData:load()
    self.data = {};

    local prefsData = readStore("prefs");
    if prefsData then
        self.data = prefsData;
    end

    local workshopData = readStore("workshop");
    self.workshopData = (workshopData and type(workshopData.mods) == "table") and workshopData.mods or {};
    local errorsData = readStore("errors");
    self.errorsData = (errorsData and type(errorsData.mods) == "table") and errorsData.mods or {};

    local alertsData = readStore("alerts");
    self.alertsData = (alertsData and type(alertsData.mods) == "table") and alertsData.mods or (prefsData and type(prefsData.alerts) == "table") and prefsData.alerts or {};

    local collectionsData = readStore("collections");
    self.collectionsData = (collectionsData and type(collectionsData.mods) == "table") and collectionsData.mods or {};

    self.data.version = self.data.version or 1;
    self.data.mods = self.data.mods or {};

    local changed = false;
    for modID, modData in pairs(self.data.mods) do
        if type(modData) ~= "table" then
            self.data.mods[modID] = nil;
            changed = true;
        end
    end
    for modID, alertData in pairs(self.alertsData) do
        if type(alertData) ~= "table" then
            self.alertsData[modID] = nil;
            changed = true;
        end
    end
    for ownerModID, collections in pairs(self.collectionsData) do
        if type(collections) ~= "table" then
            self.collectionsData[ownerModID] = nil;
            changed = true;
        else
            for name, entry in pairs(collections) do
                if type(entry) ~= "table" then
                    collections[name] = nil;
                    changed = true;
                end
            end
        end
    end

    local installedMods, installedOrder = {}, {};
    for _, directory in ipairs(getModDirectoryTable()) do
        local modInfo = getModInfo(directory);
        if modInfo then
            local modID = modInfo:getId();
            if not installedMods[modID] then
                installedMods[modID] = true;
                table.insert(installedOrder, modID);
            end
        end
    end

    for modID in pairs(self.data.mods) do
        if not installedMods[modID] then
            self.data.mods[modID] = nil;
            self.alertsData[modID] = nil;
            self.workshopData[modID] = nil;
            self.errorsData[modID] = nil;
            self.collectionsData[modID] = nil;
            changed = true;
        end
    end

    local ordered = {};
    for modID, modData in pairs(self.data.mods) do
        ordered[#ordered + 1] = { modID = modID, index = modData.index or 0 };
    end
    table.sort(ordered, compareModsByOrder);
    for i, entry in ipairs(ordered) do
        if entry.index ~= i then
            self.data.mods[entry.modID].index = i;
            changed = true;
        end
    end

    local maxIndex = #ordered;
    for _, modID in ipairs(installedOrder) do
        if not self.data.mods[modID] then
            maxIndex = maxIndex + 1;
            self.data.mods[modID] = { index = maxIndex };
            changed = true;
        end
    end

    if self.data.version < DATA_VERSION then
        for modID, modData in pairs(self.data.mods) do
            if modData.workshop then
                if self.workshopData[modID] == nil then
                    self.workshopData[modID] = modData.workshop;
                end
                modData.workshop = nil;
                changed = true;
            end
            if modData.errors then
                if self.errorsData[modID] == nil then
                    self.errorsData[modID] = modData.errors;
                end
                modData.errors = nil;
                changed = true;
            end
            if modData.category == "" then
                modData.category = nil;
            end
        end
        self.data.version = DATA_VERSION;
        changed = true;
    end

    if changed then
        self:save();

        for _, store in pairs(stores) do
            getModStorage():delete("ModManager/" .. store.filename);
        end
    end

    return self.data
end

function ModListData:clearErrors(modID)
    if self.errorsData[modID] == nil then return end
    self.errorsData[modID] = nil;
    self:save("errors");
end

function ModListData:getModErrors(modID)
    return self.errorsData[modID]
end

function ModListData:setCollection(key)
    if self.data.collection == key then return end
    self.data.collection = key;
    self:save("prefs");
end

function ModListData:getModWorkshopInfo(modID)
    return self.workshopData[modID]
end

function ModListData:updateWorkshopData(steamInfo, modMap)
    local changed = false;

    for i = 0, steamInfo:size() - 1 do
        local details = steamInfo:get(i);
        local lastUpdate = details:getTimeUpdated();
        if lastUpdate ~= 0 then
            local wid = details:getIDString();
            local mods = modMap and modMap[wid];

            if mods then
                for _, modInfo in ipairs(mods) do
                    local modID = modInfo:getId();
                    local prev = self.workshopData[modID];
                    local state = details:getState();
                    if not prev
                        or prev.workshopID ~= tonumber(wid)
                        or prev.lastUpdate ~= lastUpdate
                        or prev.state ~= state
                    then
                        self.workshopData[modID] = {
                            workshopID = tonumber(wid),
                            lastUpdate = lastUpdate,
                            state = state,
                        };
                        changed = true;

                        if prev and prev.lastUpdate ~= 0 and prev.lastUpdate ~= lastUpdate then
                            self:clearErrors(modID);
                            local alert = self.alertsData[modID];
                            if alert and alert.seen then
                                alert.seen = false;
                                self:save("alerts");
                            end
                        end
                    end
                end
            end
        end
    end

    if changed then
        self:save("workshop");
    end
    return changed
end

ModListData:load();

return ModListData