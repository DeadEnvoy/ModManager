if not getActivatedMods():contains("errorMagnifier") then
    return
end

local errorMagnifier = require("errorMagnifier_Main");
if not errorMagnifier then
    return
end

local extractModTag = errorMagnifier.extractModTag;
errorMagnifier.extractModTag = function(line, ...)
    local before, modId, remainder = extractModTag(line, ...);
    if modId and string.find(line, ")).dispatcher(Functions.lua:", 1, true) then
        return nil
    end
    return before, modId, remainder
end