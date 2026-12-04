require "ISUI/ISPanelJoypad"
require "OptionScreens/ModSelector/ModInfoPanel"

local FONT_HGT_SMALL = getTextManager():getFontHeight(UIFont.Small);
local BUTTON_HGT = FONT_HGT_SMALL + 6;

function ModInfoPanel:createChildren()
    self.titlePanel = ModInfoPanel.Title:new(0, 0, self.width);
    self.titlePanel:initialise();
    self.titlePanel:instantiate();
    self:addChild(self.titlePanel);

    self.descPanel = ModInfoPanel.Desc:new(0, self.titlePanel:getBottom() - 1, self.width);
    self.descPanel:initialise();
    self.descPanel:instantiate();
    self:addChild(self.descPanel);

    self.thumbnailPanel = ModInfoPanel.Thumbnail:new(0, self.descPanel:getBottom() - 1, self.width);
    self.thumbnailPanel:initialise();
    self.thumbnailPanel:instantiate();
    self.thumbnailPanel:setAnchorRight(true);
    self:addChild(self.thumbnailPanel);

    local prevPanel = self.thumbnailPanel;

    for _, param in ipairs(self.modInfoParams) do
        if param == "Category" then
            self[param] = ModInfoPanel.CategoryParam:new(0, prevPanel:getBottom() - 1, self.width);
            self[param]:initialise();
            self[param]:instantiate();
            self:addChild(self[param]);
            prevPanel = self[param];
        else
            self[param] = ModInfoPanel.Param:new(0, prevPanel:getBottom() - 1, self.width, param);
            self[param]:initialise();
            self[param]:instantiate();
            self:addChild(self[param]);
            prevPanel = self[param];
        end
    end

    self.supportPanel = ModInfoPanel.SupportParam:new(0, prevPanel:getBottom() - 1, self.width);
    self.supportPanel:initialise();
    self.supportPanel:instantiate();
    self.supportPanel:setVisible(false);
    self:addChild(self.supportPanel);

    self.dependenciesPanel = ModInfoPanel.InteractionParam:new(0, prevPanel:getBottom() - 1, self.width, "Dependencies");
    self.dependenciesPanel:initialise();
    self.dependenciesPanel:instantiate();
    self:addChild(self.dependenciesPanel);

    self.incompatiblePanel = ModInfoPanel.IncompatibleParam:new(0, self.dependenciesPanel:getBottom() - 1, self.width, "IncompatibleWith");
    self.incompatiblePanel:initialise();
    self.incompatiblePanel:instantiate();
    self:addChild(self.incompatiblePanel);

    self.changelogPanel = ModInfoPanel.ChangelogParam:new(0, self.incompatiblePanel:getBottom() - 1, self.width, self:getHeight() - self.incompatiblePanel:getBottom() + 1);
    self.changelogPanel:initialise();
    self.changelogPanel:instantiate();
    self:addChild(self.changelogPanel);
end

function ModInfoPanel:setModInfoVisible(visible)
    self.modInfoVisible = visible;
    for _, child in pairs(self:getChildren()) do
        child:setVisible(visible);
    end
    self:setVisible(true);
end

function ModInfoPanel:updateView(modInfo)
    self.modInfo = modInfo;

    if modInfo == nil then
        self.overlay = self.parent:getMissingOverlay();
        self:setModInfoVisible(false);
        return
    end

    self.overlay = nil;
    self:setModInfoVisible(true);

    self.titlePanel:setModInfo(modInfo);
    self.descPanel:setModInfo(modInfo);
    self.thumbnailPanel:setModInfo(modInfo);
    self.supportPanel:setModInfo(modInfo);

    local prevPanel = self.thumbnailPanel;
    for _, param in ipairs(self.modInfoParams) do
        local panel = self[param];
        panel:setModInfo(modInfo);

        local visible = true;
        if param == "LastUpdate" then
            visible = self.WorkshopID:hasWorkshopID() and self.LastUpdate:hasLastUpdate();
        end
        panel:setVisible(visible);
        if visible then
            panel:setY(prevPanel:getBottom() - 1);
            prevPanel = panel;
        end

        if param == "Author" and self.supportPanel:hasLinks() then
            self.supportPanel:setVisible(true);
            self.supportPanel:setY(prevPanel:getBottom() - 1);
            prevPanel = self.supportPanel;
        end
    end

    self.supportPanel:setVisible(self.supportPanel:hasLinks());
    self.dependenciesPanel:setVisible(true);
    self.dependenciesPanel:setY(prevPanel:getBottom() - 1);
    self.dependenciesPanel:setModInfo(modInfo);
    self.incompatiblePanel:setVisible(true);
    self.incompatiblePanel:setModInfo(modInfo);
    self.incompatiblePanel:setY(self.dependenciesPanel:getBottom() - 1);
    self.incompatiblePanel:setHeight(BUTTON_HGT);

    self.changelogPanel:setVisible(true);
    self.changelogPanel:setY(self.incompatiblePanel:getBottom() - 1);
    self.changelogPanel:setHeight(self:getHeight() - self.changelogPanel:getY());
    self.changelogPanel:recalcSize();
    self.changelogPanel:setModInfo(modInfo);

    self:setVisible(true);
end

function ModInfoPanel:recalcSize()
    ISPanelJoypad.recalcSize(self);
    for _, child in pairs(self:getChildren()) do
        child:setWidth(self.width);
        child:recalcSize();
    end
    self.incompatiblePanel:setHeight(BUTTON_HGT);

    if self.changelogPanel then
        self.changelogPanel:setY(self.incompatiblePanel:getBottom() - 1);
        self.changelogPanel:setHeight(self:getHeight() - self.changelogPanel:getY());
        self.changelogPanel:recalcSize();
    end
end

function ModInfoPanel:drawCustomRectBorder(x, y, w, h, r, g, b, a)
    if self.javaObject ~= nil then
        self.javaObject:DrawTextureScaledColor(nil, x, y, 2, h, r, g, b, a);
        self.javaObject:DrawTextureScaledColor(nil, x + 2, y, w - 4, 2, r, g, b, a);
        self.javaObject:DrawTextureScaledColor(nil, x + w - 2, y, 2, h, r, g, b, a);
        self.javaObject:DrawTextureScaledColor(nil, x + 2, y + h - 2, w - 4, 2, r, g, b, a);
    end
end

function ModInfoPanel:renderOverlay()
    local overlay = self.overlay;
    if not overlay then
        return
    end

    local linkText = overlay.linkText;
    local fullText = linkText and (overlay.prefix .. linkText .. overlay.suffix) or overlay.text;

    local textWidth = getTextManager():MeasureStringX(UIFont.Small, fullText);
    local textHeight = getTextManager():MeasureStringY(UIFont.Small, fullText);

    local x = (self.width - textWidth) / 2;
    local y = (self.height - textHeight) / 2;
    local padding = 20;
    local boxX = math.max(0, x - padding);
    local boxY = math.max(0, y - padding);
    local boxWidth = math.min(padding + textWidth + padding, self.width - boxX);
    local boxHeight = math.min(padding + textHeight + padding, self.height - boxY);

    self:drawRect(0, 0, self.width, self.height, 1.0, 0, 0, 0);
    self:drawRectBorder(0, 0, self.width, self.height, self.borderColor.a, self.borderColor.r, self.borderColor.g, self.borderColor.b);

    self:drawRect(boxX, boxY, boxWidth, boxHeight, 1.0, 0, 0, 0);
    self:drawRectBorder(boxX, boxY, boxWidth, boxHeight, self.borderColor.a, self.borderColor.r, self.borderColor.g, self.borderColor.b);

    if linkText then
        local prefixWidth = getTextManager():MeasureStringX(UIFont.Small, overlay.prefix);
        local linkWidth = getTextManager():MeasureStringX(UIFont.Small, linkText);
        local linkX = x + prefixWidth;

        self:drawText(overlay.prefix, x, y, 1.0, 1.0, 1.0, 1.0, UIFont.Small);
        self:drawText(linkText, linkX, y, 0.2, 0.6, 1.0, 0.9, UIFont.Small);
        self:drawText(overlay.suffix, linkX + linkWidth, y, 1.0, 1.0, 1.0, 1.0, UIFont.Small);

        local mx = self:getMouseX();
        local my = self:getMouseY();
        local isMouseOverLink = self:isMouseOver() and mx >= linkX and mx < linkX + linkWidth and my >= y and my < y + textHeight + 1;

        if not isMouseOverLink then
            self:drawRectBorder(linkX, y + textHeight, linkWidth, 1, 0.9, 0.2, 0.6, 1.0);
        elseif self.pressed then
            overlay.onClick();
        end
    else
        self:drawText(fullText, x, y, 1.0, 1.0, 1.0, 1.0, UIFont.Small);
    end
end

function ModInfoPanel:onMouseDown(x, y)
    self.pressed = true;
end

function ModInfoPanel:render()
    if not self.modInfoVisible then
        self:renderOverlay();
        self:renderJoypadFocus();
        self.pressed = false;
        return
    end

    if self.thumbnailPreviewImage then
        local h = self.height - self.thumbnailPanel:getBottom() - 100;
        local w = self.thumbnailPreviewImage:getWidth() * (h / self.thumbnailPreviewImage:getHeight());
        self:drawTextureScaledAspect(self.thumbnailPreviewImage, (self.width - w) / 2, self.thumbnailPanel:getBottom() + 16, w, h, 1, 1, 1, 1);
    end
    self:renderJoypadFocus();
    self.pressed = false;
end

function ModInfoPanel:new(x, y, width, height)
    local o = ISPanelJoypad:new(x, y, width, height);
    setmetatable(o, self)
    self.__index = self
    o.modInfoParams = { "Status", "Version", "Category", "Author", "ModID", "WorkshopID", "LastUpdate", "ZomboidVersion" };
    o.thumbnailPreviewImage = nil;
    o.modInfoVisible = true;
    o.overlay = nil;
    o.pressed = false;
    return o
end