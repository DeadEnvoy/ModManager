require "OptionScreens/WorkshopSubmitScreen"

local Changelog = require("ModManager/System/Changelog");

Functions.PostHook.Add(WorkshopSubmitScreen, "create", function(self)
    Functions.PostHook.Add(self.page2, "setWorkshopItem", function(page2, item)
        if not page2.parent.item then return end

        local modID, desc = nil, page2.parent.item:getSubmitDescription();

        for line in string.gmatch(desc, "[^\r\n]+") do
            modID = string.match(line, "^Mod ID:%s*(.+)$");
            if modID then break end
        end

        if not modID then return end

        local changeLog = Changelog.latestFor(modID);
        if changeLog then
            page2.parent.item:setChangeNote(changeLog);
        end
    end);
end);