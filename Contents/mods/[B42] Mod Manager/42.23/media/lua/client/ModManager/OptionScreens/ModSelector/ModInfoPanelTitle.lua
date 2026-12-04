require "ISUI/ISPanelJoypad"
require "ModManager/OptionScreens/ModSelector/ModInfoPanel"

local FONT_HGT_MEDIUM = getTextManager():getFontHeight(UIFont.Medium);
local FONT_HGT_SMALL = getTextManager():getFontHeight(UIFont.Small);
local LABEL_HGT = FONT_HGT_MEDIUM + 6;
local BUTTON_HGT = FONT_HGT_SMALL + 6;
local UI_BORDER_SPACING = 10;

ModInfoPanel.Title = ISPanelJoypad:derive("ModInfoPanelTitle");

function ModInfoPanel.Title:createChildren()
    self.title = ISLabel:new(UI_BORDER_SPACING+1, 0, LABEL_HGT, getText("UI_modselector_title"), 1.0, 1.0, 1.0, 1.0, UIFont.Medium, true);
    self:addChild(self.title);

    local btnPad = UI_BORDER_SPACING * 2 + 10;

    local hideW = math.max(
        getTextManager():MeasureStringX(UIFont.Small, getText("UI_modselector_btn_hide")),
        getTextManager():MeasureStringX(UIFont.Small, getText("UI_modselector_btn_show"))
    ) + btnPad;

    local favW = math.max(
        getTextManager():MeasureStringX(UIFont.Small, getText("UI_modselector_btn_favorite")),
        getTextManager():MeasureStringX(UIFont.Small, getText("UI_modselector_btn_unfavorite"))
    ) + btnPad;

    local enableW = math.max(
        getTextManager():MeasureStringX(UIFont.Small, getText("UI_modselector_btn_enable")),
        getTextManager():MeasureStringX(UIFont.Small, getText("UI_modselector_btn_disable"))
    ) + btnPad;

    self.hideButton = ISButton:new(0, 0, hideW, BUTTON_HGT, "", self, self.onHideClick);
    self.hideButton:initialise();
    self.hideButton:setFont(UIFont.Small);
    self:addChild(self.hideButton);

    self.favoriteButton = ISButton:new(0, 0, favW, BUTTON_HGT, "", self, self.onFavoriteClick);
    self.favoriteButton:initialise();
    self.favoriteButton:setFont(UIFont.Small);
    self:addChild(self.favoriteButton);

    self.enableButton = ISButton:new(0, 0, enableW, BUTTON_HGT, "", self, self.onEnableClick);
    self.enableButton:initialise();
    self.enableButton:setFont(UIFont.Small);
    self:addChild(self.enableButton);

    local titleCenterY = (LABEL_HGT + UI_BORDER_SPACING*2 + 1) / 2;
    self.title:setY(titleCenterY - self.title:getHeight() / 2);
    local buttonY = titleCenterY - BUTTON_HGT / 2;
    self.hideButton:setY(buttonY);
    self.favoriteButton:setY(buttonY);
    self.enableButton:setY(buttonY);

    self:layoutButtons();
end

function ModInfoPanel.Title:onFavoriteClick(button)
    if not self.parent or not self.parent.modInfo then return end
    local model = self.parent.parent.model;
    local modId = self.parent.modInfo:getId();
    model:setFavorite(modId, not model:isFavorite(modId));
end

function ModInfoPanel.Title:onHideClick(button)
    if not self.parent or not self.parent.modInfo then return end
    local modSelector = self.parent.parent;
    local model = modSelector.model;
    local modId = self.parent.modInfo:getId();
    local isHidden = model:isHidden(modId);

    local modList = modSelector.modListPanel.modList;
    local oldIndex = modList.selected;
    local oldItemCount = #modList.items;

    model:setHidden(modId, not isHidden);

    if isHidden then
        return
    end

    local newIndex = oldIndex;
    if oldIndex >= oldItemCount then
        newIndex = oldItemCount - 1;
    end
    newIndex = math.max(1, newIndex);

    if #modList.items > 0 then
        newIndex = math.min(newIndex, #modList.items);
        modList.selected = newIndex;
        modSelector.modInfoPanel:updateView(modList.items[newIndex].item.modInfo);
    else
        modList.selected = -1;
        modSelector.modInfoPanel:setVisible(false);
    end
end

function ModInfoPanel.Title:onEnableClick(button)
    if not self.parent or not self.parent.modInfo then return end
    local model = self.parent.parent.model;
    local modInfo = self.parent.modInfo;
    local modId = modInfo:getId();
    model:forceActivateMods(modInfo, not model:isModActive(modId));
end

function ModInfoPanel.Title:setModInfo(modInfo)
    local model = self.parent.parent.model;
    local modId = modInfo:getId();

    local isCollection = model.currentCollection ~= nil;
    local isProtected = isCollection and model:isProtected(modId);

    if model:isModActive(modId) then
        self.enableButton:setTitle(getText("UI_modselector_btn_disable"));
        self.enableButton:setEnable(not isProtected);
    else
        self.enableButton:setTitle(getText("UI_modselector_btn_enable"));
        self.enableButton:setEnable(not isProtected and not model.mods[modId].isIncompatible);
    end

    if model:isFavorite(modId) then
        self.favoriteButton:setTitle(getText("UI_modselector_btn_unfavorite"));
    else
        self.favoriteButton:setTitle(getText("UI_modselector_btn_favorite"));
    end

    if model:isHidden(modId) then
        self.hideButton:setTitle(getText("UI_modselector_btn_show"));
    else
        self.hideButton:setTitle(getText("UI_modselector_btn_hide"));
    end
    self.hideButton:setEnable(not isCollection and not isProtected);

    self.enableButton:setVisible(true);
    self.favoriteButton:setVisible(true);
    self.hideButton:setVisible(true);

    local fullName = modInfo:getName();
    local maxNameWidth = self.enableButton:getX() - self.title:getX() - UI_BORDER_SPACING;
    local truncatedName = fullName;
    if getTextManager():MeasureStringX(UIFont.Medium, fullName) > maxNameWidth then
        while #truncatedName > 5 and getTextManager():MeasureStringX(UIFont.Medium, truncatedName .. "...") > maxNameWidth do
            truncatedName = string.sub(truncatedName, 1, #truncatedName - 1);
        end
        truncatedName = truncatedName .. "...";
    end

    self.fullModName = fullName;
    self.truncatedModName = truncatedName;
    self.isNameTruncated = (truncatedName ~= fullName);
    self.isExpanded = false;
    self.title.name = truncatedName;
end

function ModInfoPanel.Title:layoutButtons()
    local rightX = self.width - UI_BORDER_SPACING;
    self.hideButton:setX(rightX - self.hideButton:getWidth());
    self.favoriteButton:setX(self.hideButton:getX() - UI_BORDER_SPACING - self.favoriteButton:getWidth());
    self.enableButton:setX(self.favoriteButton:getX() - UI_BORDER_SPACING - self.enableButton:getWidth());
end

function ModInfoPanel.Title:onResize()
    ISPanelJoypad.onResize(self);
    self:layoutButtons();
end

function ModInfoPanel.Title:prerender()
    ISPanelJoypad.prerender(self);
    if not self.isNameTruncated then return end

    local titleX = self.title:getX();
    local titleY = self.title:getY();
    local titleW = getTextManager():MeasureStringX(UIFont.Medium, self.truncatedModName);
    local titleH = self.title:getHeight();
    local mx = self:getMouseX();
    local my = self:getMouseY();
    local isOverTitle = mx >= titleX and mx < titleX + titleW and my >= titleY and my < titleY + titleH;

    if isOverTitle then
        if not self.isExpanded then
            self.title.name = self.fullModName;
            self.enableButton:setVisible(false);
            self.favoriteButton:setVisible(false);
            self.hideButton:setVisible(false);
            self.isExpanded = true;
        end
    elseif self.isExpanded then
        self.title.name = self.truncatedModName;
        self.enableButton:setVisible(true);
        self.favoriteButton:setVisible(true);
        self.hideButton:setVisible(true);
        self.isExpanded = false;
    end
end

function ModInfoPanel.Title:new(x, y, width)
    local o = ISPanelJoypad:new(x, y, width, LABEL_HGT + UI_BORDER_SPACING*2 + 1);
    setmetatable(o, self)
    self.__index = self
    return o
end