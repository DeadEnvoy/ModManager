require "ISUI/ISPanelJoypad"
require "ISUI/ISTextEntryBox"
require "ISUI/ISLabel"
require "ISUI/ISButton"

ModShareWindow = ISPanelJoypad:derive("ModShareWindow");

local FONT_HGT_SMALL = getTextManager():getFontHeight(UIFont.Small);
local FONT_HGT_MEDIUM = getTextManager():getFontHeight(UIFont.Medium);
local UI_BORDER_SPACING = 10;
local BUTTON_HGT = FONT_HGT_SMALL + 6;
local ENTRY_HGT = BUTTON_HGT;

function ModShareWindow:initialise()
    ISPanelJoypad.initialise(self);
    self:createChildren();
end

function ModShareWindow:createChildren()
    local y = UI_BORDER_SPACING * 4;
    local btnWid = math.max(80, self.width * 0.15);

    local modIds = {};
    for _, modId in ipairs(self.presetData) do
        table.insert(modIds, modId);
    end

    local workshopIds = {};
    local workshopSeen = {};
    for _, modId in ipairs(modIds) do
        local modData = self.model.mods[modId];
        if modData and modData.workshopIDStr and modData.workshopIDStr ~= "" then
            if not workshopSeen[modData.workshopIDStr] then
                workshopSeen[modData.workshopIDStr] = true;
                table.insert(workshopIds, modData.workshopIDStr);
            end
        end
    end

    local displayName = self.presetName;
    if self.presetName == "ActiveMods" then
        local calendar = Calendar.getInstance();
        local dateFormat = SimpleDateFormat.new("yyyy-MM-dd_HH-mm-ss", Locale.ENGLISH);
        displayName = dateFormat:format(calendar:getTime());
    end

    local modIdsString = table.concat(modIds, ";");
    local soloString = displayName .. ":" .. modIdsString;
    local workshopIdsString = table.concat(workshopIds, ";");

    local collectionModsString = "";
    for _, modId in ipairs(modIds) do
        local modData = self.model.mods[modId];
        local workshopId = modData and modData.workshopIDStr or "";
        if collectionModsString ~= "" then
            collectionModsString = collectionModsString .. ";";
        end
        if workshopId ~= "" then
            collectionModsString = collectionModsString .. modId .. "[" .. workshopId .. "]";
        else
            collectionModsString = collectionModsString .. modId;
        end
    end

    y = self:createRow(getText("UI_mainscreen_solo") .. ":", soloString, y);

    y = y + UI_BORDER_SPACING;

    y = self:createRow(getText("UI_optionscreen_multiplayer") .. " (Mods)" .. ":", modIdsString, y);

    y = y + UI_BORDER_SPACING;

    y = self:createRow(getText("UI_optionscreen_multiplayer") .. " (WorkshopItems)" .. ":", workshopIdsString, y);

    y = y + UI_BORDER_SPACING;

    y = self:createRow(getText("UI_mainscreen_collection") .. " (Mods)" .. ":", collectionModsString, y);

    y = y + UI_BORDER_SPACING;

    local requiredHeight = y + BUTTON_HGT + UI_BORDER_SPACING;
    self:setY(self.y + (self.height - requiredHeight) / 2);
    self:setHeight(requiredHeight);

    self.closeButton = ISButton:new(self.width / 2 - btnWid / 2, self.height - UI_BORDER_SPACING - BUTTON_HGT, btnWid, BUTTON_HGT, getText("UI_btn_close"), self, self.onClose);
    self.closeButton:initialise();
    self.closeButton:instantiate();
    self.closeButton:setAnchorTop(false);
    self.closeButton:setAnchorBottom(true);
    self:addChild(self.closeButton);

    self:insertNewLineOfButtons(self.closeButton);

    self.onResolutionChangeEvent = function(oldw, oldh, neww, newh)
        if self:isReallyVisible() then
            self:onResolutionChange(oldw, oldh, neww, newh);
        end
    end
    Events.OnResolutionChange.Add(self.onResolutionChangeEvent);
end

function ModShareWindow:createRow(title, content, y)
    local label = ISLabel:new(UI_BORDER_SPACING, y, FONT_HGT_MEDIUM, title, 1, 1, 1, 1, UIFont.Medium, true);
    label:initialise();
    label:instantiate();
    self:addChild(label);
    y = y + FONT_HGT_MEDIUM + 4;

    local copyBtn = ISButton:new(UI_BORDER_SPACING, y, ENTRY_HGT, ENTRY_HGT, "", self, self.onCopy);
    copyBtn:initialise();
    copyBtn:instantiate();
    copyBtn:setImage(getTexture("media/ui/ModManager/Icons/" .. FONT_HGT_SMALL .. "/Copy.png"));
    copyBtn:forceImageSize(FONT_HGT_SMALL, FONT_HGT_SMALL);
    copyBtn.internal = content;
    copyBtn:setTooltip(getText("UI_modpresets_copy"));
    self:addChild(copyBtn);

    local entry = ISTextEntryBox:new(content, copyBtn:getRight() + UI_BORDER_SPACING, y, self.width - (UI_BORDER_SPACING * 3) - ENTRY_HGT, ENTRY_HGT);
    entry:initialise();
    entry:instantiate();
    entry:setEditable(false);
    entry:setSelectable(true);
    self:addChild(entry);

    self:insertNewLineOfButtons(copyBtn, entry);

    return y + ENTRY_HGT
end

function ModShareWindow:onCopy(button)
    if button.internal then
        Clipboard.setClipboard(button.internal);
    end
end

function ModShareWindow:onClose()
    if self.onResolutionChange then
        Events.OnResolutionChange.Remove(self.onResolutionChange);
        self.onResolutionChange = nil;
    end
    self:setVisible(false);
    self:removeFromUIManager();
    if ModSelector and ModSelector.instance and ModSelector.instance.exportWindow == self then
        ModSelector.instance.exportWindow = nil;
    end
    if self.returnToUI then
        self.returnToUI:setVisible(true);
        if self.joyfocus then
            self.returnToUI.joyfocus = self.joyfocus;
            self.joyfocus.focus = self.returnToUI;
        end
    end
end

function ModShareWindow:onResolutionChange(oldw, oldh, neww, newh)
    self:setX((neww - self.width) / 2);
    self:setY((newh - self.height) / 2);
end

function ModShareWindow:prerender()
    self:drawRect(0, 0, self.width, self.height, self.backgroundColor.a, self.backgroundColor.r, self.backgroundColor.g, self.backgroundColor.b);
    self:drawRectBorder(0, 0, self.width, self.height, self.borderColor.a, self.borderColor.r, self.borderColor.g, self.borderColor.b);
    self:drawTextCentre(getText("UI_btn_share") .. ": " .. self.presetName, self.width / 2, UI_BORDER_SPACING + 1, 1, 1, 1, 1, UIFont.Medium);
end

function ModShareWindow:render()
    ISPanelJoypad.render(self);
end

function ModShareWindow:onGainJoypadFocus(joypadData)
    ISPanelJoypad.onGainJoypadFocus(self, joypadData);
    self:setISButtonForB(self.closeButton);
end

function ModShareWindow:new(x, y, width, height, model, presetName, presetData)
    local o = ISPanelJoypad:new(x, y, width, height);
    setmetatable(o, self)
    self.__index = self
    o.borderColor = { r = 1, g = 1, b = 1, a = 0.2 };
    o.backgroundColor = { r = 0, g = 0, b = 0, a = 0.9 };
    o.model = model;
    o.presetName = presetName;
    o.presetData = presetData;
    o.anchorLeft = true;
    o.anchorRight = true;
    o.anchorTop = true;
    o.anchorBottom = true;
    return o
end