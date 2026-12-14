if isServer() then return end

local ModListUtil = {};

function ModListUtil.splitModIDs(str)
    if type(str) ~= "string" then return {} end
    local list = {};
    local seen = {};
    for _, id in ipairs(luautils.split(str, ";")) do
        local trimmed = luautils.trim(id);
        if trimmed ~= "" and not seen[trimmed] then
            seen[trimmed] = true;
            table.insert(list, trimmed);
        end
    end
    return list
end

local function collectRequireChildren(modId)
    local children = {};
    local modInfo = getModInfoByID(modId);
    local req = modInfo and modInfo:getRequire();
    if req then
        for i = 0, req:size() - 1 do
            local childId = req:get(i);
            childId = childId and luautils.trim(childId);
            if childId ~= "" then
                children[childId] = true;
            end
        end
    end
    return children
end

function ModListUtil.getRequiredMods(startIds, acceptChild)
    local visited = {};
    local stack = {};
    for _, id in ipairs(startIds) do
        if id and id ~= "" and not visited[id] then
            visited[id] = true;
            table.insert(stack, id);
        end
    end

    while #stack > 0 do
        local currentId = table.remove(stack);
        local children = collectRequireChildren(currentId);
        for childId in pairs(children) do
            if not visited[childId] and (not acceptChild or acceptChild(childId)) then
                visited[childId] = true;
                table.insert(stack, childId);
            end
        end
    end
    return visited
end

function ModListUtil.getProtectedModIDs(ownerModID)
    local startIds = { "ModManager" };
    if ownerModID and ownerModID ~= "ModManager" then
        table.insert(startIds, ownerModID);
    end
    return ModListUtil.getRequiredMods(startIds)
end

function ModListUtil.markForRemoval(targetId, toRemove, activeSet, getChildren)
    local stack = { targetId };
    while #stack > 0 do
        local current = table.remove(stack);
        if activeSet[current] and not toRemove[current] then
            toRemove[current] = true;
            local children = getChildren(current);
            if children then
                for childId in pairs(children) do
                    table.insert(stack, childId);
                end
            end
        end
    end
end

return ModListUtil