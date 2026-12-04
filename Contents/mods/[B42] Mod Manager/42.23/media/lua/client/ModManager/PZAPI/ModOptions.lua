require "PZAPI/ModOptions"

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

local function readStoredOptions(otherOptions, applyValues)
    local file = getModStorage():reader("ModOptions.ini");
    if file == nil then return end
    local line = file:readLine();
    while line ~= nil do
        local t = luautils.split(line, "|");
        if t[1] ~= nil and t[2] ~= nil and t[3] ~= nil then
            local options = PZAPI.ModOptions.Dict[t[2]];
            local option = options ~= nil and options.dict[t[3]] or nil;
            if option ~= nil then
                if applyValues and option.type == t[1] then
                    applyOptionValue(option, t[4]);
                end
            else
                table.insert(otherOptions, line);
            end
        else
            table.insert(otherOptions, line);
        end
        line = file:readLine();
    end
    file:close();
end

function PZAPI.ModOptions:load()
    local otherOptions = {};
    readStoredOptions(otherOptions, true);
    self.OtherOptions = otherOptions;
    fileLoaded = true;
end

local function serializeOptionValue(option)
    if option.type == "multipletickbox" then
        local data = "";
        for _, tick in ipairs(option.values) do
            data = data .. tostring(tick.value) .. " ";
        end
        return data
    elseif option.type == "combobox" then
        return tostring(option.selected)
    elseif option.type == "colorpicker" then
        local color = option.color;
        return tostring(color.r) .. " " .. tostring(color.g) .. " " .. tostring(color.b) .. " " .. tostring(color.a)
    elseif option.type == "keybind" then
        if option.element ~= nil then
            option.key = option.element.keyCode;
        end
        return tostring(tonumber(option.key))
    end
    return tostring(option.value)
end

function PZAPI.ModOptions:save()
    if not fileLoaded then
        readStoredOptions(self.OtherOptions, false);
        fileLoaded = true;
    end

    local writer = getModStorage():writer("ModOptions.ini");
    if writer == nil then
        return
    end
    for _, options in ipairs(self.Data) do
        for _, option in ipairs(options.data) do
            if option.getValue ~= nil then
                local data = option.type .. "|" .. options.modOptionsID .. "|" .. option.id .. "|";
                writer:write(data .. serializeOptionValue(option) .. "\r\n");
            end
        end
    end
    for _, line in ipairs(self.OtherOptions) do
        local t = luautils.split(line, "|");
        local options = t[2] ~= nil and self.Dict[t[2]] or nil;
        local option = options ~= nil and options.dict[t[3]] or nil;
        if option == nil or option.type ~= t[1] then
            writer:write(line);
        end
    end
    writer:close();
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