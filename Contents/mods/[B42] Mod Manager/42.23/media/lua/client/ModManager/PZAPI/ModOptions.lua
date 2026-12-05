require "PZAPI/ModOptions"

local vanilla_load = PZAPI.ModOptions.load;
local vanilla_save = PZAPI.ModOptions.save;

local fileLoaded = false;

local function applyOptionValue(option, rawValue)
    local stringToBoolean = { ["true"] = true, ["false"] = false };
    if option.type == "textentry" then
        if rawValue ~= "" then
            option.value = rawValue;
        end
    elseif option.type == "tickbox" then
        local value = stringToBoolean[rawValue];
        if value ~= nil then
            option.value = value;
        end
    elseif option.type == "slider" then
        local value = tonumber(rawValue);
        if value ~= nil then
            option.value = value;
        end
    elseif option.type == "multipletickbox" then
        local parts = luautils.split(rawValue, " ");
        for i, part in ipairs(parts) do
            local value = stringToBoolean[part];
            if value ~= nil and option.values[i] ~= nil then
                option.values[i].value = value;
            end
        end
    elseif option.type == "combobox" then
        local value = tonumber(rawValue);
        if value ~= nil then
            option.selected = value;
        end
    elseif option.type == "colorpicker" then
        local parts = luautils.split(rawValue, " ");
        if #parts == 4 then
            local r, g, b, a = tonumber(parts[1]), tonumber(parts[2]), tonumber(parts[3]), tonumber(parts[4]);
            if r ~= nil and g ~= nil and b ~= nil and a ~= nil then
                option.color = { r = r, g = g, b = b, a = a };
            end
        end
    elseif option.type == "keybind" then
        local value = tonumber(rawValue);
        if value ~= nil then
            option.key = value;
        end
    end
end

local function readStoredLines(self)
    local realDict = self.Dict;
    self.Dict = {};
    vanilla_load(self);
    local storedLines = self.OtherOptions;
    self.Dict = realDict;
    return storedLines
end

local function applyStoredLines(self, storedLines, applyValues)
    local kept = {};
    for _, line in ipairs(storedLines) do
        local t = luautils.split(line, "|");
        if t[1] ~= nil and t[2] ~= nil and t[3] ~= nil and t[4] ~= nil then
            local options = self.Dict[t[2]];
            local option = options ~= nil and options.dict[t[3]] or nil;
            if option == nil then
                table.insert(kept, line);
            elseif applyValues and option.type == t[1] then
                applyOptionValue(option, t[4]);
            end
        else
            table.insert(kept, line);
        end
    end
    return kept
end

function PZAPI.ModOptions:load()
    getModStorage():delete("ModOptions.ini");
    self.OtherOptions = applyStoredLines(self, readStoredLines(self), true);
    fileLoaded = true;
end

function PZAPI.ModOptions:save()
    if not fileLoaded then
        self.OtherOptions = applyStoredLines(self, readStoredLines(self), false);
        fileLoaded = true;
    end

    vanilla_save(self);
end

function PZAPI.ModOptions.Options:addImage(imagePath, secondParam)
    local option = { type = "image", path = imagePath, width = nil };
    if type(secondParam) == "number" then
        if secondParam > 1 then
            option.width = 1.0;
        elseif secondParam < 0 then
            option.width = 0.0;
        else
            option.width = secondParam;
        end
    end
    table.insert(self.data, option);
    return option
end