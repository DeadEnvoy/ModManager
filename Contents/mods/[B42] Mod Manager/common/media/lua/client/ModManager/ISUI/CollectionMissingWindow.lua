require "ISUI/ISPanelJoypad"
require "ISUI/ISButton"

local SteamWorkshopQuery = require("ModManager/System/SteamWorkshopQuery");

CollectionMissingWindow = ISPanelJoypad:derive("CollectionMissingWindow");

local FONT_HGT_SMALL = getTextManager():getFontHeight(UIFont.Small);
local FONT_HGT_MEDIUM = getTextManager():getFontHeight(UIFont.Medium);
local FONT_HGT_LARGE = getTextManager():getFontHeight(UIFont.Large);

local ROW_HGT = FONT_HGT_MEDIUM + 6;
local ROW_SPACING = 5;

local MissingModsPanel = ISPanelJoypad:derive("CollectionMissingPanel");

function MissingModsPanel:new(x, y, width, height, rows)
    local o = ISPanelJoypad:new(x, y, width, height);
    setmetatable(o, self)
    self.__index = self
    o.rows = rows;
    o.borderColor.a = 0;
    return o
end

function MissingModsPanel:createChildren()
    local y = 0;
    self.buttons = {};
    for _, row in ipairs(self.rows) do
        local button = ISButton:new(25, y, self.width - 50, ROW_HGT, row.label, self, MissingModsPanel.onRowMouseDown);
        button:initialise();
        button:instantiate();
        button:setFont(UIFont.Medium);
        button.workshopId = row.workshopId;
        self:addChild(button);
        table.insert(self.buttons, button);
        y = y + ROW_HGT + ROW_SPACING;
    end
    self:setScrollHeight(math.max(0, y - ROW_SPACING));
end

function MissingModsPanel:onResize()
    if self.buttons then
        for _, button in ipairs(self.buttons) do
            button:setWidth(self.width - 50);
        end
    end
end

function MissingModsPanel:onMouseWheel(del)
    if self:getScrollHeight() > self:getHeight() then
        self:setYScroll(self:getYScroll() - (del * 20));
        return true
    end
    return false
end

function MissingModsPanel:onRowMouseDown(button)
    activateSteamOverlayToWorkshopItem(button.workshopId);
end

function MissingModsPanel:prerender()
    ISPanelJoypad.prerender(self);
    self:setStencilRect(0, 0, self.width, self.height);
end

function MissingModsPanel:render()
    ISPanelJoypad.render(self);
    self:clearStencilRect();
    self:repaintStencilRect(0, 0, self.width, self.height);
end

function CollectionMissingWindow:new(x, y, width, height, rows)
    local o = ISPanelJoypad:new(x, y, width, height);
    setmetatable(o, self)
    self.__index = self
    o.rows = rows;
    o.backgroundColor.a = 0.9;
    return o
end

function CollectionMissingWindow:prerender()
    ISPanelJoypad.prerender(self);
    local titleY = 5;
    local subtitleY = math.max(35, titleY + FONT_HGT_LARGE + 5);
    self:drawTextCentre(getText("UI_modselector_missingModsTitle"), self.width / 2, titleY, 1, 1, 1, 1, UIFont.Large);
    self:drawTextCentre(getText("UI_modselector_missingModsText"), self.width / 2, subtitleY, 0.8, 0.8, 0.8, 1, UIFont.Small);
end

function CollectionMissingWindow:createChildren()
    local titleY = 5;
    local subtitleY = math.max(35, titleY + FONT_HGT_LARGE + 5);
    local panelTop = subtitleY + FONT_HGT_SMALL + 5;
    self.panel = MissingModsPanel:new(10, panelTop, self.width - 20, self.height - panelTop - 50, self.rows);
    self.panel:initialise();
    self.panel:instantiate();
    self.panel:setAnchorRight(true);
    self.panel:setAnchorBottom(true);
    self.panel:addScrollBars();
    self.panel:setScrollChildren(true);
    self.panel.vscroll.doSetStencil = false;
    self:addChild(self.panel);

    self.okButton = ISButton:new(self.width / 2 - 75, self.height - 40, 150, 30, getText("UI_Ok"), self, CollectionMissingWindow.onOk);
    self.okButton:initialise();
    self.okButton:instantiate();
    self:addChild(self.okButton);
    self:insertNewLineOfButtons(self.okButton);

    self.onResolutionChangeEvent = function(_, _, neww, newh)
        if self:isReallyVisible() then
            self:onResolutionChange(neww, newh);
        end
    end
    Events.OnResolutionChange.Add(self.onResolutionChangeEvent);
end

function CollectionMissingWindow:onResolutionChange(neww, newh)
    local titleY = 5;
    local subtitleY = math.max(35, titleY + FONT_HGT_LARGE + 5);
    local panelTop = subtitleY + FONT_HGT_SMALL + 5;
    local width = math.max(600, neww * 0.35);
    local height = math.max(400, newh * 0.4);

    self:setX((neww - width) / 2);
    self:setY((newh - height) / 2);
    self:setWidth(width);
    self:setHeight(height);

    self.panel:setX(10);
    self.panel:setY(panelTop);
    self.panel:setWidth(self.width - 20);
    self.panel:setHeight(self.height - panelTop - 50);
    self.panel:onResize();

    self.okButton:setX(self.width / 2 - 75);
    self.okButton:setY(self.height - 40);
end

function CollectionMissingWindow:onGainJoypadFocus(joypadData)
    ISPanelJoypad.onGainJoypadFocus(self, joypadData);
    self:setISButtonForA(self.okButton);
    self:setISButtonForB(self.okButton);
end

function CollectionMissingWindow:onOk()
    self:onClose();
end

function CollectionMissingWindow:onClose()
    if self.onResolutionChangeEvent then
        Events.OnResolutionChange.Remove(self.onResolutionChangeEvent);
        self.onResolutionChangeEvent = nil;
    end
    self:setVisible(false);
    self:removeFromUIManager();
    if ModSelector and ModSelector.instance and ModSelector.instance.missingModsWindow == self then
        ModSelector.instance.missingModsWindow = nil;
    end
    if self.prevJoypadFocus then
        local joypadData = JoypadState.getMainMenuJoypad();
        if joypadData then
            joypadData.focus = self.prevJoypadFocus;
            updateJoypadFocus(joypadData);
        end
        self.prevJoypadFocus = nil;
    end
end

function CollectionMissingWindow:open(collection, missingState)
    if not missingState then
        return
    end

    local rowsByItem = {};
    local rows = {};
    for _, modId in ipairs(missingState.missingMods) do
        local workshopId = collection:getModWorkshopID(modId);
        if workshopId then
            local row = rowsByItem[workshopId];
            if not row then
                row = { workshopId = workshopId, label = SteamWorkshopQuery.getItemTitle(workshopId) or modId };
                rowsByItem[workshopId] = row;
                table.insert(rows, row);
            end
        end
    end

    if #rows == 0 or not missingState.opensWindow then
        activateSteamOverlayToWorkshopItem(collection.workshopID);
        return
    end

    if NewCollectionDialog and NewCollectionDialog.instance and NewCollectionDialog.instance:getIsVisible() then
        NewCollectionDialog:hide();
    end

    local screenW = getCore():getScreenWidth();
    local screenH = getCore():getScreenHeight();
    local width = math.max(600, screenW * 0.35);
    local height = math.max(400, screenH * 0.4);

    local window = CollectionMissingWindow:new((screenW - width) / 2, (screenH - height) / 2, width, height, rows);
    window:initialise();
    window:instantiate();
    window:setAlwaysOnTop(true);
    window:addToUIManager();
    window:setCapture(true);
    window:bringToTop();

    if ModSelector and ModSelector.instance then
        ModSelector.instance.missingModsWindow = window;
    end

    local joypadData = JoypadState.getMainMenuJoypad();
    if joypadData then
        window.prevJoypadFocus = joypadData.focus;
        joypadData.focus = window;
        updateJoypadFocus(joypadData);
    end
end