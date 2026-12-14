local manifest = require("ModManager/Data/AssetManifest");

local RestartChecker = {};

local STATE_FILE = "RestartChecker.cfg";

local loadedSnapshot = nil;

local function hasFile(modID, relativeDir, nameFilter)
    local files = listFilesInModDirectory(modID, relativeDir);
    if files == nil then
        return nil
    end
    for i = 0, files:size() - 1 do
        local name = string.lower(files:get(i));
        if nameFilter(name) then
            return true
        end
    end
    return false
end

local function modDeclaresRestart(modID)
    local reader = getModFileReader(modID, "mod.info", false);
    if reader == nil then
        return false
    end
    local declared = false;
    local line = reader:readLine();
    while line ~= nil do
        local key, value = line:match("^%s*([%w%-]+)%s*=%s*(.-)%s*$");
        if key and key:lower() == "requirerestart" then
            declared = (value ~= "" and value:lower() ~= "false" and value ~= "0");
            break;
        end
        line = reader:readLine();
    end
    reader:close();
    return declared
end

local function modShipsMesh(modID, meshName)
    local meshBase = meshName:match("([^/]+)$");
    local dir = meshName:match("^(.*)/");
    local probeDir = dir and dir ~= "" and ("media/models_X/" .. dir) or "media/models_X";
    return hasFile(modID, probeDir, function(name)
        local base = name:match("^(.*)%.[^.]+$") or name;
        return base == meshBase
    end);
end

local function buildPlan(oldIds, newIds, state)
    local bootMods = state.bootMods;
    local oldSet, newSet = {}, {};
    for i = 1, #oldIds do oldSet[oldIds[i]] = true end
    for i = 1, (newIds and #newIds or 0) do newSet[newIds[i]] = true end

    local changed = {};
    for id in pairs(oldSet) do
        if not newSet[id] then table.insert(changed, { id = id, added = false }) end
    end
    for id in pairs(newSet) do
        if not oldSet[id] then table.insert(changed, { id = id, added = true }) end
    end
    if #changed == 0 then
        return false
    end

    local animsByDir = manifest.animsByDir;
    local eagerMeshes = manifest.eagerMeshes;
    local lazyMeshes = manifest.lazyMeshes;
    local banks = manifest.banks;

    local eagerAnims = {};
    for dir, names in pairs(animsByDir) do
        if manifest.eagerDirs[dir] then
            for name in pairs(names) do
                eagerAnims[name] = true;
            end
        end
    end

    local meshSets = { { set = eagerMeshes, lazy = false }, { set = lazyMeshes, lazy = true } };

    for _, change in ipairs(changed) do
        local modID = change.id;
        local added = change.added;
        local bootActive = false;
        if bootMods then
            for _, id in ipairs(bootMods) do
                if id == modID then
                    bootActive = true;
                    break;
                end
            end
        end

        if modDeclaresRestart(modID) then
            return true
        end

        local bankFilter;
        if added then
            bankFilter = function(name)
                return name:sub(-5) == ".bank";
            end
        elseif banks then
            bankFilter = function(name)
                return banks[name] == true;
            end
        end
        if bankFilter and hasFile(modID, "media/sound/banks", bankFilter) and added ~= bootActive then
            return true
        end

        if hasFile(modID, "media/AnimSets", function(name)
            return name == "defaults.xml";
        end) and added ~= bootActive then
            return true
        end

        for dir in pairs(manifest.eagerDirs) do
            local collides = hasFile(modID, "media/anims_X/" .. dir, function(name)
                local base = name:match("^(.*)%.[^.]+$") or name;
                return eagerAnims[base] == true
            end);
            if collides and added ~= bootActive then
                return true
            end
        end

        for _, meshSet in ipairs(meshSets) do
            if not meshSet.lazy or state.worldSession then
                for meshName in pairs(meshSet.set) do
                    if not meshSet.lazy or eagerMeshes[meshName] ~= true then
                        local ships = modShipsMesh(modID, meshName);
                        if ships and (meshSet.lazy or added ~= bootActive) then
                            return true
                        end
                    end
                end
            end
        end
    end

    return false
end

local function freshState()
    return { pendingRestart = false, worldSession = false, bootMods = {}, boot = {}, snapshot = {} };
end

local function writeStateFile(state)
    local writer = getModStorage():writer(STATE_FILE);
    if writer == nil then
        return
    end
    writer:write("pendingRestart=" .. (state.pendingRestart and "1" or "0") .. "\n");
    writer:write("worldSession=" .. (state.worldSession and "1" or "0") .. "\n");
    writer:write("[bootMods]\n");
    for _, id in ipairs(state.bootMods) do
        writer:write(id .. "\n");
    end
    writer:write("[boot]\n");
    for _, name in ipairs(state.boot) do
        writer:write(name .. "\n");
    end
    writer:write("[snapshot]\n");
    for _, name in ipairs(state.snapshot) do
        writer:write(name .. "\n");
    end
    writer:close();
end

local function readStateFile()
    local reader = getModStorage():reader(STATE_FILE);
    if reader == nil then
        return nil
    end
    local state = freshState();
    local section = nil;
    local line = reader:readLine();
    while line ~= nil do
        if line == "[bootMods]" then
            section = "bootMods";
        elseif line == "[boot]" then
            section = "boot";
        elseif line == "[snapshot]" then
            section = "snapshot";
        elseif line:sub(1, 15) == "pendingRestart=" then
            state.pendingRestart = line:sub(16) == "1";
        elseif line:sub(1, 13) == "worldSession=" then
            state.worldSession = line:sub(14) == "1";
        elseif section and line ~= "" then
            table.insert(state[section], line);
        end
        line = reader:readLine();
    end
    reader:close();
    return state
end

local function currentNonVanillaMeshNames()
    local result = {};
    local meshes = getScriptManager():getAllAnimationsMeshes();
    for i = 0, meshes:size() - 1 do
        local key = string.lower(meshes:get(i):getScriptObjectFullType());
        if manifest.animMeshes[key] ~= true then
            table.insert(result, key);
        end
    end
    return result
end

local function showRestartModal()
    local modal = ISModalDialog:new(
        (getCore():getScreenWidth() - 350) / 2,
        (getCore():getScreenHeight() - 150) / 2,
        350, 150,
        getText("UI_restart_game_to_apply"),
        false,
        nil, nil, nil);
    modal:initialise();
    modal:setCapture(true);
    modal:setAlwaysOnTop(true);
    modal:addToUIManager();
    local joypadData = JoypadState.getMainMenuJoypad();
    if joypadData then
        modal.prevFocus = joypadData.focus;
        joypadData.focus = modal;
        updateJoypadFocus(joypadData);
    end
end

local function profileIds(profile)
    local ids = {};
    local mods = profile:getMods();
    for i = 0, mods:size() - 1 do
        table.insert(ids, mods:get(i));
    end
    return ids
end

local function resyncLoadedSnapshot()
    local candidates = { "default", "currentGame", "serversettings" };
    for _, id in ipairs(candidates) do
        local profile = ActiveMods.getById(id);
        if not ActiveMods.requiresResetLua(profile) then
            loadedSnapshot = profileIds(profile);
            return id
        end
    end
    return nil
end

function RestartChecker:ResetLua(profile, reason)
    resyncLoadedSnapshot();
    local oldIds = loadedSnapshot;
    local newIds = profileIds(ActiveMods.getById(profile));
    loadedSnapshot = newIds;

    local state = readStateFile();
    if state == nil then
        state = freshState();
    end
    local ok, restartRequired = pcall(buildPlan, oldIds, newIds, state);
    if not ok then
        print("[RestartChecker] detection failed: " .. tostring(restartRequired));
        restartRequired = false;
    end
    state.pendingRestart = restartRequired;
    state.snapshot = currentNonVanillaMeshNames();
    writeStateFile(state);
    getCore():ResetLua(profile, reason);
end

local function onGameStart()
    local state = readStateFile();
    if state == nil then
        state = freshState();
    end
    state.worldSession = true;
    writeStateFile(state);
end

local function onProcessStart()
    local state = freshState();
    state.boot = currentNonVanillaMeshNames();
    state.bootMods = profileIds(ActiveMods.getById("default"));
    writeStateFile(state);
end

local function onPostResetLua(reason)
    if isClient() or luautils.stringStarts(reason, "ServerSettings") then
        return
    end
    resyncLoadedSnapshot();
    local state = readStateFile();
    if state == nil then
        return
    end
    local bootSet = {};
    for _, name in ipairs(state.boot) do bootSet[name] = true end
    local snapshotSet = {};
    for _, name in ipairs(state.snapshot) do snapshotSet[name] = true end

    local restartRequired = state.pendingRestart;
    for _, name in ipairs(currentNonVanillaMeshNames()) do
        if not snapshotSet[name] and not bootSet[name] then
            restartRequired = true;
            break;
        end
    end

    state.pendingRestart = false;
    state.snapshot = currentNonVanillaMeshNames();
    writeStateFile(state);

    if restartRequired then
        showRestartModal();
    end
end

loadedSnapshot = profileIds(ActiveMods.getById("default"));

Events.OnLoadSoundBanks.Add(onProcessStart);
Events.OnGameStart.Add(onGameStart);
Events.OnResetLua.Add(onPostResetLua);

return RestartChecker