local SteamWorkshopQuery = {};
local ModListData = require("ModManager/Util/ModListData");

LuaEventManager.AddEvent("OnWorkshopUpdate");

SteamWorkshopQuery.isRunning = false;

local modMap, hasQueried = {}, false;
local sessionActive = false;

function SteamWorkshopQuery.OnSteamQueryCompleted(status, info)
    if not ipairs then return end
    if not sessionActive then
        SteamWorkshopQuery.isRunning = false;
        return
    end
    SteamWorkshopQuery.isRunning = false;
    if status == "Completed" then
        ModListData:updateWorkshopData(info, modMap);
    end
    modMap = {};
    triggerEvent("OnWorkshopUpdate");
end

function SteamWorkshopQuery.query()
    if not getSteamModeActive() then return; end

    sessionActive = true;

    if hasQueried then
        triggerEvent("OnWorkshopUpdate");
        return
    end
    hasQueried = true;

    modMap = {};
    local workshopIDs = java.util.ArrayList.new();
    local addedIDs = {};

    local directories = getModDirectoryTable();
    for _, directory in ipairs(directories) do
        local modInfo = getModInfo(directory);
        if modInfo then
            local workshopID = modInfo:getWorkshopID();

            if workshopID and workshopID ~= "" then
                if not modMap[workshopID] then
                    modMap[workshopID] = {};
                end
                table.insert(modMap[workshopID], modInfo);

                if not addedIDs[workshopID] then
                    workshopIDs:add(workshopID);
                    addedIDs[workshopID] = true;
                end
            end
        end
    end

    if not workshopIDs:isEmpty() then
        SteamWorkshopQuery.isRunning = true;
        querySteamWorkshopItemDetails(workshopIDs, SteamWorkshopQuery.OnSteamQueryCompleted, nil);
    else
        triggerEvent("OnWorkshopUpdate");
    end
end

Events.OnMainMenuEnter.Add(SteamWorkshopQuery.query);

Events.OnPreMapLoad.Add(function()
    sessionActive = false;
    hasQueried = false;
    modMap = {};
    SteamWorkshopQuery.isRunning = false;
end);

return SteamWorkshopQuery