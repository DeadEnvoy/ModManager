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
    local keptByModID = {};
    local directories = getModDirectoryTable();
    for _, directory in ipairs(directories) do
        local modInfo = getModInfo(directory);
        local workshopID = modInfo and modInfo:getWorkshopID();

        if workshopID and workshopID ~= "" then
            local modID = modInfo:getId();
            local kept = keptByModID[modID];
            if not kept then
                keptByModID[modID] = { workshopID = workshopID, modInfo = modInfo };
            else
                local canonical = getModInfoByID(modID);
                if canonical and canonical:getDir() == directory then
                    kept.workshopID = workshopID;
                    kept.modInfo = modInfo;
                end
            end
        end
    end

    for _, kept in pairs(keptByModID) do
        local wid = kept.workshopID;
        if modMap[wid] then
            table.insert(modMap[wid], kept.modInfo);
        else
            modMap[wid] = { kept.modInfo };
            workshopIDs:add(wid);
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