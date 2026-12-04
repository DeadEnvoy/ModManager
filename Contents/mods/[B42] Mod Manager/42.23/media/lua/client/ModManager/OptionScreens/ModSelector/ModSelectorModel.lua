require "OptionScreens/ModSelector/ModSelectorModel"

local MLOS_sorting = require("OptionScreens/ModSelector/MLOS_sorting");
local ModListData = require("ModManager/Util/ModListData");
local ModListUtil = require("ModManager/Util/ModListUtil");
local ModOrderRules = require("ModManager/Util/ModOrderRules");
local CollectionState = require("ModManager/System/CollectionState");
local RestartChecker = require("ModManager/System/RestartChecker");

ModSelector.Model.CATEGORIES = {
    "Animals",
    "Animations",
    "Armor",
    "Audio",
    "Balance",
    "Building",
    "Crafting",
    "Clothing",
    "Climate",
    "Equipment",
    "Farming",
    "Food",
    "Framework",
    "Immersion",
    "Interface",
    "Items",
    "Lighting",
    "Localization",
    "Literature",
    "Map",
    "Misc",
    "Models",
    "Modpack",
    "Multiplayer",
    "Overhaul",
    "Performance",
    "QoL",
    "Quests",
    "Realistic",
    "Roleplay",
    "Scenario",
    "Silly/Fun",
    "Skills",
    "Textures",
    "Traits",
    "Utility",
    "Vehicles",
    "Voices",
    "Weapons",
    "Zombies",
}

local CATEGORY_LOOKUP = {};
for _, name in ipairs(ModSelector.Model.CATEGORIES) do
    CATEGORY_LOOKUP[string.lower(name)] = name;
end
CATEGORY_LOOKUP["vehicle"] = "Vehicles";
CATEGORY_LOOKUP["utilities"] = "Utility";

local SUPPORT_SERVICES = {
    { key = "tribute", name = "Tribute", urlPrefix = "https://web.tribute.tg/" },
    { key = "ko-fi", name = "Ko-fi", urlPrefix = "https://ko-fi.com/" },
    { key = "buy-me-a-coffee", name = "Buy Me a Coffee", urlPrefix = "https://buymeacoffee.com/" },
    { key = "donationalerts", name = "DonationAlerts", urlPrefix = "https://www.donationalerts.com/" },
    { key = "patreon", name = "Patreon", urlPrefix = "https://www.patreon.com/" },
    { key = "boosty", name = "Boosty", urlPrefix = "https://boosty.to/" }
}

local function getSupportLinks(modID)
    local reader = getModFileReader(modID, "mod.info", false);
    if not reader then return {} end

    local values = {};
    local line = reader:readLine();
    while line do
        local key, value = line:match("^%s*([%w%-]+)%s*=%s*(.-)%s*$");
        if key and value and value ~= "" then
            values[key] = value;
        end
        line = reader:readLine();
    end
    reader:close();

    local links = {};

    local supportValue = values["support"];
    if supportValue then
        local usedServices = {};
        for entry in string.gmatch(supportValue, "[^,%s]+") do
            local url = entry:match("^https://steamcommunity%.com/linkfilter/%?u=(.+)$") or entry;
            for _, service in ipairs(SUPPORT_SERVICES) do
                if not usedServices[service.name] and string.sub(url, 1, #service.urlPrefix) == service.urlPrefix then
                    usedServices[service.name] = true;
                    table.insert(links, { name = service.name, url = "https://steamcommunity.com/linkfilter/?u=" .. url });
                    break;
                end
            end
        end
    end

    if #links > 0 then
        return links
    end

    for _, service in ipairs(SUPPORT_SERVICES) do
        local url = values[service.key];
        if url and string.sub(url, 1, #service.urlPrefix) == service.urlPrefix then
            table.insert(links, { name = service.name, url = "https://steamcommunity.com/linkfilter/?u=" .. url });
        end
    end

    return links
end

local function computeIsHidden(hidden, collection, modId, isExtra)
    return hidden and not (collection and (collection.memberSet[modId] or isExtra))
end

local original_new = ModSelector.Model.new;
function ModSelector.Model:new(view)
    local o = original_new(self, view);
    o.currentSort = "name";
    o.currentCollection = nil;
    o.collectionMods = nil;
    o.incompatibles = {};
    o.requirements = {};
    return o
end

function ModSelector.Model:getSortFunc()
    if self.currentSort == "date_added" then
        return function(a, b) return a.indexAdded > b.indexAdded end
    elseif self.currentSort == "date_updated" then
        ---@diagnostic disable-next-line: undefined-field
        return function(a, b)
            local tA = a.timeUpdated or 0;
            local tB = b.timeUpdated or 0;
            if tA ~= tB then
                return tA > tB
            end
            ---@diagnostic disable-next-line: undefined-field
            return not string.sort(a.name, b.name)
        end
    end
    ---@diagnostic disable-next-line: undefined-field
    return function(a, b) return not string.sort(a.name, b.name) end
end

function ModSelector.Model:sortMods()
    local sortFunc = self:getSortFunc();

    table.sort(self.sortedMods, function(a, b)
        if a.favorite and not b.favorite then return true end
        if not a.favorite and b.favorite then return false end
        return sortFunc(a, b)
    end);
end

function ModSelector.Model:setSort(sortType)
    self.currentSort = sortType;
    self:sortMods();
    self.view:refreshListView();
end

function ModSelector.Model:isHidden(id)
    local modData = ModListData.data.mods[id];
    return modData and modData.hidden == true
end

function ModSelector.Model:setHidden(id, isHidden, suppressView)
    ModListData.data.mods[id].hidden = isHidden;
    ModListData:save("prefs");

    local modData = self.mods[id];
    if modData then
        modData.isHidden = computeIsHidden(isHidden, self.collectionMods, id, modData.isExtra);
    end

    if not suppressView then
        self.view:refreshListView();
    end
end

function ModSelector.Model:getCategory(id)
    local known = self:isCategoryLocked(id);
    if known then
        return known
    end
    local modData = ModListData.data.mods[id];
    return modData and modData.category
end

function ModSelector.Model:setCategory(id, category)
    if self:isCategoryLocked(id) then
        return
    end
    local mods = ModListData.data.mods;
    mods[id].category = category;
    ModListData:save("prefs");

    local modData = self.mods[id];
    if modData then
        modData.category = self:getCategory(id);
    end

    self.view:updateView();
end

function ModSelector.Model:isCategoryLocked(modId)
    local modInfo = getModInfoByID(modId);
    local rawCategory = modInfo and modInfo:getCategory() or "";
    if rawCategory == "" then return false end
    local primary = rawCategory:match("^%s*([^,]-)%s*[,]") or rawCategory:match("^%s*(.-)%s*$");
    return CATEGORY_LOOKUP[string.lower(primary)] or false
end

function ModSelector.Model:isFavorite(id)
    return self.favs[id] == true
end

function ModSelector.Model:setFavorite(id, isFavorite)
    self.favs[id] = isFavorite and true or nil;

    local modData = self.mods[id];
    if modData then
        modData.favorite = isFavorite and true or false;
    end

    local sortFunc = self:getSortFunc();
    local isFav = modData and modData.favorite and true or false;
    local list = self.sortedMods;
    local removed = false;
    for i = 1, #list do
        if list[i] == modData then
            table.remove(list, i);
            removed = true;
            break;
        end
    end
    if removed then
        local inserted = false;
        for i = 1, #list do
            local other = list[i];
            local otherFav = other.favorite and true or false;
            if (isFav and not otherFav)
                or (isFav == otherFav and sortFunc(modData, other)) then
                table.insert(list, i, modData);
                inserted = true;
                break;
            end
        end
        if not inserted then
            table.insert(list, modData);
        end
    end

    self:saveModDataToFile();
    self.view:refreshListView();
end

function ModSelector.Model:setCollection(collection)
    self.currentCollection = collection;
    ModListData:setCollection(collection and collection.name or nil);
end

function ModSelector.Model:reloadMods()
    self:loadModDataFromFile();

    local modListData = ModListData.data;

    self.modsByDateAdded = {};
    if modListData.mods then
        local sorted = {};
        for modID, data in pairs(modListData.mods) do
            table.insert(sorted, { id = modID, index = data.index });
        end
        table.sort(sorted, function(a, b) return (a.index or 0) < (b.index or 0) end);
        for _, item in ipairs(sorted) do
            table.insert(self.modsByDateAdded, item.id);
        end
    end

    ---@diagnostic disable-next-line: undefined-field
    table.wipe(self.mods);
    ---@diagnostic disable-next-line: undefined-field
    table.wipe(self.sortedMods);

    self.incompatibles = {};
    self.requirements = {};

    for _, directory in ipairs(getModDirectoryTable()) do
        local modInfoFromDir = getModInfo(directory);
        if modInfoFromDir then
            local modId = modInfoFromDir:getId();
            local modInfo = getModInfoByID(modId);
            if modInfo and not self.mods[modId] then
                local data = {};
                data.modId = modId;
                data.modInfo = modInfo;
                data.name = modInfo:getName();
                data.icon = modInfo:getIcon();
                data.iconTexture = Texture.trygetTexture(data.icon);
                data.author = modInfo:getAuthor() or "";
                data.category = self:getCategory(modId);
                data.defaultActive = self:isModActive(modId);
                data.favorite = self:isFavorite(modId);
                data.indexAdded = self:indexByDateAdded(modId);
                data.supportLinks = getSupportLinks(modId);

                local workshopInfo = ModListData:getModWorkshopInfo(modId);
                if workshopInfo and workshopInfo.lastUpdate and workshopInfo.lastUpdate ~= 0 then
                    data.workshopIDStr = tostring(workshopInfo.workshopID);
                else
                    data.workshopIDStr = "";
                end

                data.timeUpdated = (workshopInfo and workshopInfo.lastUpdate) or 0;
                data.workshopState = (workshopInfo and workshopInfo.state) or "";

                data.source = modInfo:getSource();
                data.isAvailable = modInfo:isAvailable();

                self.mods[modId] = data;
                table.insert(self.sortedMods, data);
            end
        end
    end

    self.ModsEnabled = getCore():getOptionModsEnabled();

    self:buildDependencyGraph();

    self:sortMods();

    self.initialModsOrder = {};
    local activeModArray = self:getActiveMods():getMods();
    for i = 0, activeModArray:size() - 1 do
        table.insert(self.initialModsOrder, activeModArray:get(i));
    end

    self:refreshMods();
end

function ModSelector.Model:restoreInitialMods()
    local modArray = self:getActiveMods():getMods();
    modArray:clear();
    for _, modId in ipairs(self.initialModsOrder) do
        modArray:add(modId);
    end
end

function ModSelector.Model:buildDependencyGraph()
    local function addIncompatibles(id, data)
        self.incompatibles[id] = self.incompatibles[id] or {};
        if data == nil then return end
        for i = 0, data:size() - 1 do
            local rawId = data:get(i);
            local id2 = rawId and luautils.trim(rawId);
            if id2 and id2 ~= "" and id2 ~= id then
                self.incompatibles[id][id2] = true;

                self.incompatibles[id2] = self.incompatibles[id2] or {};
                self.incompatibles[id2][id] = true;
            end
        end
    end

    local function addRequire(id, data)
        self.requirements[id] = self.requirements[id] or { dependsOn = {}, neededFor = {} };
        if data == nil then return end
        for i = 0, data:size() - 1 do
            local rawId = data:get(i);
            local id2 = rawId and luautils.trim(rawId);
            if id2 and id2 ~= "" then
                self.requirements[id2] = self.requirements[id2] or { dependsOn = {}, neededFor = {} };

                self.requirements[id].dependsOn[id2] = true;
                self.requirements[id2].neededFor[id] = true;
            end
        end
    end

    for modId, modData in pairs(self.mods) do
        self.incompatibles[modId] = self.incompatibles[modId] or {};
        self.requirements[modId] = self.requirements[modId] or { dependsOn = {}, neededFor = {} };

        addIncompatibles(modId, modData.modInfo:getIncompatible());
        addRequire(modId, modData.modInfo:getRequire());
    end
end

function ModSelector.Model:computeProtectedMods()
    self.protectedMods = ModListUtil.getProtectedModIDs(self.currentCollection and self.currentCollection.ownerModID);
end

function ModSelector.Model:isProtected(id)
    return self.protectedMods ~= nil and self.protectedMods[id] == true
end

function ModSelector.Model:isSortLocked(collection)
    collection = collection or self.currentCollection;
    if not collection then return false end
    return not collection.options:get("autoSort") and not ModOrderRules.hasOrderConflict(self.collectionMods.kept)
end

function ModSelector.Model:hasCollectionOrderMismatch(collection)
    collection = collection or self.currentCollection;
    if not collection then return false end

    local activeMods = self:getActiveMods():getMods();
    if activeMods:size() == 0 then return false end

    return not ModOrderRules.isMemberOrderValid(collection, activeMods)
end

function ModSelector.Model:getCollectionFinalOrder(collection, modIDs)
    if collection.options:get("autoSort") == false
        and not ModOrderRules.hasOrderConflict(modIDs)
    then
        return modIDs
    end

    local modItems = {};
    for _, modId in ipairs(modIDs) do
        local modInfo = getModInfoByID(modId);
        table.insert(modItems, {
            item = {
                modId = modId,
                modInfo = modInfo,
                name = modInfo:getName(),
                icon = modInfo:getIcon(),
            },
        });
    end
    return MLOS_sorting:SortModsOrder(modItems)
end

function ModSelector.Model:isOptional(modId, collection)
    collection = collection or self.currentCollection;
    if not collection then return false end
    return collection:isOptional(modId)
end

function ModSelector.Model:isModListed(modId)
    local collection = self.collectionMods;
    if not collection then return true end
    return collection.memberSet[modId] == true or (self.mods[modId] and self.mods[modId].isExtra)
end

function ModSelector.Model:refreshMods()
    self:computeProtectedMods();
    self.collectionMods = nil;
    if self.currentCollection then
        self.collectionMods = ModOrderRules.resolve(self.currentCollection, { activeMods = self:getActiveMods() });
    end
    local collection = self.collectionMods;

    local activeSet = {};
    local activeMods = self:getActiveMods();
    local activeModArray = activeMods:getMods();
    for i = 0, activeModArray:size() - 1 do
        activeSet[activeModArray:get(i)] = true;
    end

    for modId, modData in pairs(self.mods) do
        modData.isActive = activeSet[modId] == true;
        modData.favorite = self:isFavorite(modId);
        modData.isProtected = self.currentCollection ~= nil and self:isProtected(modId);
        modData.isExtra = collection and CollectionState.isExtraMod(modId, activeMods, collection, self.protectedMods);
        modData.isHidden = computeIsHidden(self:isHidden(modId), collection, modId, modData.isExtra);
        modData.isOptional = self:isOptional(modId);
        modData.category = self:getCategory(modId);
        modData.errors = ModListData:getModErrors(modId);
    end

    self:updateIncompatibleFlags();

    local total, active, enabled, disabled = 0, 0, 0, 0;
    for _, modData in pairs(self.mods) do
        total = total + 1;
        if modData.defaultActive then active = active + 1 end
        if modData.isActive and not modData.defaultActive then enabled = enabled + 1 end
        if not modData.isActive and modData.defaultActive then disabled = disabled + 1 end
    end
    self.modCounts = { total = self.currentCollection and #self.currentCollection.mods or total, active = active, enabled = enabled, disabled = disabled };

    self.view:updateView();
end

function ModSelector.Model:updateIncompatibleFlags()
    local queue = {};

    for modId, modData in pairs(self.mods) do
        local directIncompatibles = self.incompatibles[modId];
        local incMap = {};
        if directIncompatibles then
            for id in pairs(directIncompatibles) do
                incMap[id] = true;
            end
        end
        modData.incompatibleWith = incMap;
        modData.isIncompatible = false;
        modData.requireMods = self.requirements[modId].dependsOn;

        if directIncompatibles then
            for activeId in pairs(directIncompatibles) do
                if self.mods[activeId] and self.mods[activeId].isActive then
                    modData.isIncompatible = true;
                    table.insert(queue, modId);
                    break;
                end
            end
        end
    end

    local head = 1;
    while head <= #queue do
        local currentId = queue[head];
        head = head + 1;

        local req = self.requirements[currentId];
        if req and req.neededFor then
            local parentData = self.mods[currentId];
            local parentIncWith = parentData and parentData.incompatibleWith;
            for childId in pairs(req.neededFor) do
                local childData = self.mods[childId];
                if childData then
                    if parentIncWith then
                        for conflictId in pairs(parentIncWith) do
                            childData.incompatibleWith[conflictId] = true;
                        end
                    end

                    if not childData.isIncompatible then
                        childData.isIncompatible = true;
                        table.insert(queue, childId);
                    end
                end
            end
        end
    end
end

function ModSelector.Model:filterMods(category, searchWord, favoriteMode, onlyEnabled, onlyDisabled, showHidden)
    ---@diagnostic disable-next-line: undefined-field
    table.wipe(self.currentMods);

    local collection = self.collectionMods;

    for _, modData in ipairs(self.sortedMods) do
        local show = true;
        if collection and not collection.memberSet[modData.modId] and not modData.isExtra then
            show = false;
        end

        if category ~= "" and modData.category ~= category then
            show = false;
        end

        if not showHidden and modData.isHidden and searchWord == "" then
            show = false;
        end

        if searchWord ~= "" then
            local isMatch = false;
            if string.find(string.lower(modData.name), searchWord, 1, true) then
                isMatch = true;
            elseif string.find(string.lower(modData.modId), searchWord, 1, true) then
                isMatch = true;
            elseif string.find(modData.workshopIDStr, searchWord, 1, true) then
                isMatch = true;
            elseif string.find(string.lower(modData.author), searchWord, 1, true) then
                isMatch = true;
            elseif modData.requireMods then
                for depId in pairs(modData.requireMods) do
                    if string.find(string.lower(depId), searchWord, 1, true) then
                        isMatch = true;
                        break;
                    end
                    local depMod = self.mods[depId];
                    if depMod and depMod.name and string.find(string.lower(depMod.name), searchWord, 1, true) then
                        isMatch = true;
                        break;
                    end
                end
            end

            if not isMatch then
                show = false;
            end
        end

        if favoriteMode and not modData.favorite then
            show = false;
        end

        if onlyEnabled and not onlyDisabled then
            if not modData.isActive then
                show = false;
            end
        elseif not onlyEnabled and onlyDisabled then
            if modData.isActive then
                show = false;
            end
        end

        if show then
            table.insert(self.currentMods, modData);
        end
    end

    local canShowMissing = not favoriteMode and category == "" and not (onlyEnabled and not onlyDisabled);
    if self.currentCollection and canShowMissing then
        local addedMissing = {};
        for _, modId in ipairs(self.collectionMods.members) do
            if not self.mods[modId] and not addedMissing[modId] and not self:isOptional(modId) then
                addedMissing[modId] = true;
                if searchWord == "" or string.find(string.lower(modId), searchWord, 1, true) then
                    table.insert(self.currentMods, {
                        modId = modId,
                        isMissing = true,
                        isOptional = false,
                    });
                end
            end
        end
    end
end

function ModSelector.Model:indexByDateAdded(modID)
    for index, v in ipairs(self.modsByDateAdded) do
        if v == modID then
            return index
        end
    end
    return -1
end

function ModSelector.Model:loadModDataFromFile()
    ---@diagnostic disable-next-line: undefined-field
    table.wipe(self.presets);
    ---@diagnostic disable-next-line: undefined-field
    table.wipe(self.favs);

    local file = getModStorage():reader("pz_modlist_settings.cfg");
    if file == nil then return end
    local line = file:readLine();
    local count = 0;
    while line ~= nil do
        if luautils.stringStarts(line, "!fav!") and count == 0 then
            local sepIndex = string.find(line, ":");
            local modsString = "";
            if sepIndex ~= nil then
                modsString = string.sub(line, sepIndex + 1);
            end
            for i, val in ipairs(luautils.split(modsString, ";")) do
                local modId = val:match("^\\?(.+)") or val;
                if modId ~= "" then self.favs[modId] = true end
            end
        else
            local sepIndex = string.find(line, ":");
            local presetName = "";
            local modsString = "";
            if sepIndex ~= nil then
                presetName = string.sub(line, 0, sepIndex - 1);
                modsString = string.sub(line, sepIndex + 1);
            end
            if presetName ~= "" then
                self.presets[presetName] = {};
                for i, val in ipairs(luautils.split(modsString, ";")) do
                    local modId = val:match("^\\?(.+)") or val;
                    if modId ~= "" then
                        table.insert(self.presets[presetName], modId);
                    end
                end
            end
        end
        count = count + 1;
        line = file:readLine();
    end
    file:close();
end

function ModSelector.Model:saveModDataToFile()
    local file = getModStorage():writer("pz_modlist_settings.cfg");
    local modsStrTable = {};
    for modId, modData in pairs(self.mods) do
        if modData.favorite then
            table.insert(modsStrTable, modId);
            table.insert(modsStrTable, ";");
        end
    end
    file:write("!fav!:" .. table.concat(modsStrTable) .. "\n");
    for name, data in pairs(self.presets) do
        modsStrTable = {};
        for _, id in ipairs(data) do
            table.insert(modsStrTable, id);
            table.insert(modsStrTable, ";");
        end
        file:write(name .. ":" .. table.concat(modsStrTable) .. "\n");
    end
    file:close();
end

function ModSelector.Model:getPresetShareText(name)
    return name .. ":" .. table.concat(self.presets[name], ";") .. "\n"
end

function ModSelector.Model:addSharedPreset(button)
    if button.internal == "OK" then
        local line = button.parent.entry:getText();
        local sepIndex = string.find(line, ":");
        local presetName = "";
        local modsString = "";
        if sepIndex ~= nil then
            presetName = string.sub(line, 0, sepIndex - 1);
            modsString = string.sub(line, sepIndex + 1);
        end
        if presetName ~= "" then
            self.presets[presetName] = {};
            for i, val in ipairs(luautils.split(modsString, ";")) do
                table.insert(self.presets[presetName], val);
            end
            self:saveModDataToFile();
        end
    end
end

function ModSelector.Model:getDependentModsToDisable(modInfo, dependents, visited)
    dependents = dependents or {};
    visited = visited or {};
    local modId = modInfo:getId();
    if visited[modId] then return dependents end
    visited[modId] = true;

    if self.requirements[modId] and self.requirements[modId].neededFor then
        for dependentId, _ in pairs(self.requirements[modId].neededFor) do
            if self.mods[dependentId] and self:isModActive(dependentId) then
                table.insert(dependents, self.mods[dependentId].modInfo);
                self:getDependentModsToDisable(self.mods[dependentId].modInfo, dependents, visited);
            end
        end
    end
    return dependents
end

function ModSelector.Model:onConfirmDisable(modInfo)
    self:forceActivateMods(modInfo, false, true);
end

function ModSelector.Model:forceActivateMods(modInfo, activate, bypassConfirm, suppressRefresh, keepHidden)
    if not modInfo then return end
    local modId = modInfo:getId();
    local isModActive = self:isModActive(modId);

    if isModActive == activate then return end

    if not activate and self.currentCollection and self:isProtected(modId) then
        return
    end

    if activate then
        if self:isHidden(modId) and not keepHidden then
            self:setHidden(modId, false, true);
        end

        if modInfo:isAvailable() and not self.mods[modId].isIncompatible then
            self:setModActive(modId, true);
            self.mods[modId].isActive = true;

            if self:isModActive(modId) and self.requirements[modId] and self.requirements[modId].dependsOn then
                for reqId in pairs(self.requirements[modId].dependsOn) do
                    if self.mods[reqId] then
                        self:forceActivateMods(self.mods[reqId].modInfo, true, true, true, keepHidden);
                    end
                end
            end
        end
    else
        if not bypassConfirm then
            local dependents = self:getDependentModsToDisable(modInfo);
            if #dependents > 0 then
                local dependentData = {};
                for _, depInfo in ipairs(dependents) do
                    table.insert(dependentData, { name = depInfo:getName(), modId = depInfo:getId() });
                end
                local screenW = getCore():getScreenWidth();
                local screenH = getCore():getScreenHeight();
                local w = math.max(600, screenW * 0.35);
                local h = math.max(400, screenH * 0.4);
                local dialog = ModSelector.DisableConfirmWindow:new((screenW - w) / 2, (screenH - h) / 2, w, h, dependentData, self, modInfo);
                dialog:initialise();
                ModSelector.instance.disableConfirmWindow = dialog;
                dialog:addToUIManager();
                dialog:setCapture(true);
                dialog:bringToTop();
                return
            end
        end

        self:setModActive(modId, false);
        self.mods[modId].isActive = false;
        if not self:isModActive(modId) then
            for id, _ in pairs(self.requirements[modId].neededFor) do
                self:forceActivateMods(self.mods[id].modInfo, false, true, true);
            end
        end
    end

    if suppressRefresh then
        self:updateIncompatibleFlags();
    else
        self:refreshMods();
    end
end

local FONT_HGT_SMALL = getTextManager():getFontHeight(UIFont.Small);
local FONT_HGT_MEDIUM = getTextManager():getFontHeight(UIFont.Medium);
local FONT_HGT_LARGE = getTextManager():getFontHeight(UIFont.Large);

ModSelector.DisableConfirmPanel = ISPanelJoypad:derive("DisableConfirmPanel");
local DisableConfirmPanel = ModSelector.DisableConfirmPanel;

function DisableConfirmPanel:new(x, y, width, height, data)
    local o = ISPanelJoypad:new(x, y, width, height);
    setmetatable(o, self)
    self.__index = self
    o.data = data;
    o.borderColor.a = 0;
    return o
end

function DisableConfirmPanel:createChildren()
    local y = 0;
    local buttonHeight = FONT_HGT_MEDIUM + 6;
    local spacing = 5;
    self.buttons = {};
    for _, v in ipairs(self.data) do
        local button = ISButton:new(25, y, self.width - 50, buttonHeight, v.name, self,
            DisableConfirmPanel.onOptionMouseDown);
        button.modData = v;
        button:initialise();
        button:instantiate();
        button:setFont(UIFont.Medium);
        self:addChild(button);
        table.insert(self.buttons, button);
        y = y + buttonHeight + spacing;
    end
    self:setScrollHeight(math.max(0, y - spacing));
end

function DisableConfirmPanel:onResize()
    if self.buttons then
        for _, button in ipairs(self.buttons) do
            button:setWidth(self.width - 50);
        end
    end
end

function DisableConfirmPanel:onMouseWheel(del)
    if self:getScrollHeight() > self:getHeight() then
        self:setYScroll(self:getYScroll() - (del * 20));
        return true
    end
    return false
end

function DisableConfirmPanel:onOptionMouseDown(button)
    local modId = button.modData and button.modData.modId;
    if modId then
        self.parent:closeAndSelect(modId);
    end
end

function DisableConfirmPanel:prerender()
    ISPanelJoypad.prerender(self);
    self:setStencilRect(0, 0, self.width, self.height);
end

function DisableConfirmPanel:render()
    ISPanelJoypad.render(self);
    self:clearStencilRect();
    self:repaintStencilRect(0, 0, self.width, self.height);
end

ModSelector.DisableConfirmWindow = ISPanelJoypad:derive("DisableConfirmWindow");
local DisableConfirmWindow = ModSelector.DisableConfirmWindow;

function DisableConfirmWindow:new(x, y, width, height, data, model, modToDisable)
    local o = ISPanelJoypad:new(x, y, width, height);
    setmetatable(o, self)
    self.__index = self
    o.data = data;
    o.model = model;
    o.modToDisable = modToDisable;
    o.backgroundColor.a = 0.9;
    return o
end

function DisableConfirmWindow:prerender()
    ISPanelJoypad.prerender(self);
    local titleY = 5;
    local subtitleY = math.max(35, titleY + FONT_HGT_LARGE + 5);
    self:drawTextCentre(getText("UI_modselector_disableWarningTitle"), self.width / 2, titleY, 1, 1, 1, 1, UIFont.Large);
    self:drawTextCentre(getText("UI_modselector_disableWarningText"), self.width / 2, subtitleY, 0.8, 0.8, 0.8, 1, UIFont.Small);
end

function DisableConfirmWindow:createChildren()
    local titleY = 5;
    local subtitleY = math.max(35, titleY + FONT_HGT_LARGE + 5);
    local panelTop = subtitleY + FONT_HGT_SMALL + 5;
    self.panel = DisableConfirmPanel:new(10, panelTop, self.width - 20, self.height - panelTop - 50, self.data);
    self.panel:initialise();
    self.panel:instantiate();
    self.panel:setAnchorRight(true);
    self.panel:setAnchorBottom(true);
    self.panel:addScrollBars();
    self.panel:setScrollChildren(true);
    self.panel.vscroll.doSetStencil = false;
    self:addChild(self.panel);

    self.btnDisable = ISButton:new(self.width / 2 - 150 - 5, self.height - 40, 150, 30, getText("UI_btn_accept"), self, DisableConfirmWindow.onOptionMouseDown);
    self.btnDisable.internal = "DISABLE";
    self.btnDisable:initialise();
    self.btnDisable:instantiate();
    self:addChild(self.btnDisable);

    self.btnCancel = ISButton:new(self.width / 2 + 5, self.height - 40, 150, 30, getText("UI_btn_cancel"), self, DisableConfirmWindow.onOptionMouseDown);
    self.btnCancel.internal = "CANCEL";
    self.btnCancel:initialise();
    self.btnCancel:instantiate();
    self:addChild(self.btnCancel);

    self.onResolutionChangeEvent = function(_, _, neww, newh)
        if self:isReallyVisible() then
            self:onResolutionChange(neww, newh);
        end
    end
    Events.OnResolutionChange.Add(self.onResolutionChangeEvent);
end

function DisableConfirmWindow:onResolutionChange(neww, newh)
    local width = math.max(600, neww * 0.35);
    local height = math.max(400, newh * 0.4);
    local titleY = 5;
    local subtitleY = math.max(35, titleY + FONT_HGT_LARGE + 5);
    local panelTop = subtitleY + FONT_HGT_SMALL + 5;

    self:setX((neww - width) / 2);
    self:setY((newh - height) / 2);
    self:setWidth(width);
    self:setHeight(height);

    self.panel:setX(10);
    self.panel:setY(panelTop);
    self.panel:setWidth(self.width - 20);
    self.panel:setHeight(self.height - panelTop - 50);
    self.panel:onResize();

    self.btnDisable:setX(self.width / 2 - 150 - 5);
    self.btnDisable:setY(self.height - 40);

    self.btnCancel:setX(self.width / 2 + 5);
    self.btnCancel:setY(self.height - 40);
end

function DisableConfirmWindow:onClose()
    if self.onResolutionChangeEvent then
        Events.OnResolutionChange.Remove(self.onResolutionChangeEvent);
        self.onResolutionChangeEvent = nil;
    end
    self:setVisible(false);
    self:removeFromUIManager();
    if ModSelector.instance then
        ModSelector.instance.disableConfirmWindow = nil;
    end
end

function DisableConfirmWindow:onOptionMouseDown(button)
    self:onClose();
    if button.internal == "DISABLE" then
        self.model:onConfirmDisable(self.modToDisable);
    end
end

function DisableConfirmWindow:closeAndSelect(modId)
    self:onClose();

    local modSelector = ModSelector.instance;
    modSelector:setVisible(true);

    local modList = modSelector.modListPanel.modList;
    local targetIndex = -1;
    for i, item in ipairs(modList.items) do
        if item.item.modId == modId then
            targetIndex = i;
            break;
        end
    end

    if targetIndex ~= -1 then
        modList.selected = targetIndex;
        modList:ensureVisible(targetIndex);
        if modList.onmousedown then
            modList.onmousedown(modList.target, modList.items[targetIndex].item);
        end
    end
end

function ModSelector.Model:resolveActiveConflicts()
    local activeMods = self:getActiveMods();
    local modArray = activeMods:getMods();
    if modArray:size() <= 1 then return false end

    local activeSet = {};
    local activeList = {};
    local orderMap = {};
    for i = 0, modArray:size() - 1 do
        local modId = modArray:get(i);
        activeSet[modId] = true;
        table.insert(activeList, modId);
        orderMap[modId] = i + 1;
    end

    local toRemove = {};

    local function markForRemoval(targetId)
        ModListUtil.markForRemoval(targetId, toRemove, activeSet, function(current)
            local req = self.requirements[current];
            return req and req.neededFor
        end);
    end

    local function dependsOnMod(childId, parentId)
        local stack = { childId };
        local visited = {};
        while #stack > 0 do
            local curr = table.remove(stack);
            if not visited[curr] then
                visited[curr] = true;
                local req = self.requirements[curr];
                if req and req.dependsOn then
                    if req.dependsOn[parentId] then
                        return true
                    end
                    for dep in pairs(req.dependsOn) do
                        table.insert(stack, dep);
                    end
                end
            end
        end
        return false
    end

    local function declares(a, b)
        local mod = self.mods[a];
        local inc = mod and mod.modInfo and mod.modInfo:getIncompatible();
        if not inc then return false end
        for j = 0, inc:size() - 1 do
            local raw = inc:get(j);
            local targetId = raw and luautils.trim(raw);
            if targetId and targetId ~= "" then
                if targetId == b or dependsOnMod(b, targetId) then
                    return true
                end
            end
        end
        return false
    end

    local function pickVictim(a, b)
        if self:isProtected(a) and not self:isProtected(b) then return b end
        if self:isProtected(b) and not self:isProtected(a) then return a end

        local aDeclaresB = declares(a, b);
        local bDeclaresA = declares(b, a);
        if aDeclaresB and not bDeclaresA then return b end
        if bDeclaresA and not aDeclaresB then return a end

        return (orderMap[a] > orderMap[b]) and a or b
    end

    for _, modId in ipairs(activeList) do
        local modData = self.mods[modId];
        local activeConflicts = (modData and modData.incompatibleWith) or self.incompatibles[modId];
        if activeSet[modId] and not toRemove[modId] and activeConflicts then
            for otherId in pairs(activeConflicts) do
                if activeSet[otherId] and not toRemove[otherId] then
                    local victim = pickVictim(modId, otherId);
                    markForRemoval(victim);
                end
            end
        end
    end

    local hasRemovals = false;
    for _ in pairs(toRemove) do
        hasRemovals = true;
        break;
    end

    if hasRemovals then
        for modId in pairs(toRemove) do
            activeMods:removeMod(modId);
            activeSet[modId] = nil;
            if self.mods[modId] then
                self.mods[modId].isActive = false;
            end
        end

        local currentList = {};
        for i = 0, modArray:size() - 1 do
            local modId = modArray:get(i);
            if self.mods[modId] then
                table.insert(currentList, modId);
            end
        end
        self:correctAndSaveModOrder(currentList);
    end
end

local vanilla_acceptChanges = ModSelector.Model.acceptChanges;
ModSelector.vanillaAcceptChanges = vanilla_acceptChanges;

function ModSelector.Model:acceptChanges()
    self:resolveActiveConflicts();
    self:saveModDataToFile();

    local activeMods = self:getActiveMods();

    activeMods:checkMissingMods();
    activeMods:checkMissingMaps();

    if self.loadGameFolder then
        return vanilla_acceptChanges(self)
    end

    if self.isNewGame then
        NewGameScreen.instance:setVisible(true, self.joyfocus);
    elseif self.isServerSettingsMods then
        local result = {};
        local mods = activeMods:getMods();
        for i = 0, mods:size() - 1 do
            local id = mods:get(i);
            local info = self.mods[id].modInfo;
            table.insert(result, { modID = id, modInfo = info });
        end
        self.serverSettingsFinishFunc(result);
        self.isServerSettingsMods = false;
        return
    else
        saveModsFile();

        local defaultMods = ActiveMods.getById("default");
        local currentMods = ActiveMods.getById("currentGame");
        currentMods:copyFrom(defaultMods);

        MainScreen.instance.bottomPanel:setVisible(true);
    end

    local reset = self.ModsEnabled ~= getCore():getOptionModsEnabled();
    if ActiveMods.requiresResetLua(activeMods) then
        reset = true;
    end
    if reset then
        local activeModList = activeMods:getMods();
        local currentIds = {};
        local currentCount = 0;
        for i = 0, activeModList:size() - 1 do
            currentIds[activeModList:get(i)] = true;
            currentCount = currentCount + 1;
        end

        local isDuplicate = false;

        for _, data in pairs(self.presets) do
            if #data == currentCount then
                local match = true;
                for _, id in ipairs(data) do
                    if not currentIds[id] then
                        match = false;
                        break;
                    end
                end
                if match then
                    isDuplicate = true;
                    break;
                end
            end
        end

        local HISTORY_LIMIT = 30;
        local historyLines = {};
        local file = getModStorage():reader("HistoryData.cfg") or getModStorage():reader("ModManager/HistoryData.cfg");

        if file then
            local line = file:readLine();
            while line ~= nil do
                if not isDuplicate then
                    local sepIndex = string.find(line, ":");
                    if sepIndex then
                        local modsStr = string.sub(line, sepIndex + 1);
                        local historyIds = {};
                        local historyCount = 0;
                        for _, modId in ipairs(luautils.split(modsStr, ";")) do
                            if modId ~= "" then
                                historyIds[modId] = true;
                                historyCount = historyCount + 1;
                            end
                        end

                        if historyCount == currentCount then
                            local match = true;
                            for id, _ in pairs(currentIds) do
                                if not historyIds[id] then
                                    match = false;
                                    break;
                                end
                            end
                            if match then isDuplicate = true end
                        end
                    end
                end
                table.insert(historyLines, line);
                line = file:readLine();
            end
            file:close();
        end

        if not isDuplicate then
            table.sort(historyLines, function(a, b) return a > b end);

            while #historyLines >= HISTORY_LIMIT do
                table.remove(historyLines);
            end

            local sdf = SimpleDateFormat.new("yyyy-MM-dd_HH-mm-ss", Locale.ENGLISH);
            local dateStr = sdf:format(getTimestampMs());
            local modsStrTable = {};
            for i = 0, activeModList:size() - 1 do
                table.insert(modsStrTable, activeModList:get(i));
                table.insert(modsStrTable, ";");
            end
            local newLine = dateStr .. ":" .. table.concat(modsStrTable);

            table.insert(historyLines, 1, newLine);

            local writer = getModStorage():writer("HistoryData.cfg");
            if writer then
                for _, str in ipairs(historyLines) do
                    writer:write(str .. "\r\n");
                end
                writer:close();
            end
        end

        if self.isNewGame then
            RestartChecker:ResetLua("currentGame", "NewGameMods");
        else
            MainScreen.instance.bottomPanel:setVisible(false);
            RestartChecker:ResetLua("default", "modsChanged");
        end
    end
end

function ModSelector.Model:discardChanges()
    if self.loadGameFolder then
        local saveFolder = self.loadGameFolder;
        self.loadGameFolder = nil;

        LoadGameScreen.instance:onSavefileModsChanged(saveFolder);
        LoadGameScreen.instance:setVisible(true, self.joyfocus);
        return
    end

    if self.isNewGame then
        NewGameScreen.instance:setVisible(true, self.joyfocus);
        return
    end

    if self.isServerSettingsMods then
        local result = {};
        local mods = self:getActiveMods():getMods();
        for i = 0, mods:size() - 1 do
            local id = mods:get(i);
            local info = self.mods[id].modInfo;
            table.insert(result, { modID = id, modInfo = info });
        end
        self.serverSettingsFinishFunc(result);
        self.isServerSettingsMods = false;
        return
    end

    MainScreen.instance.bottomPanel:setVisible(true);
end