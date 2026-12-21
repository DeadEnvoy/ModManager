require "ISUI/ISPanelJoypad"
require "ISUI/ISComboBox"

require "ModManager/ISUI/ModPresetsWindow"
require "ModManager/ISUI/CollectionMissingWindow"
require "ModManager/OptionScreens/ModSelector/ModSelectorModel"

local ModListData = require("ModManager/Util/ModListData");
local ModOrderRules = require("ModManager/Util/ModOrderRules");
local Collections = require("ModManager/Util/Collections");

local FONT_HGT_SMALL = getTextManager():getFontHeight(UIFont.Small);
local BUTTON_HGT = FONT_HGT_SMALL + 6;
local UI_BORDER_SPACING = 10;

local STEAM_ICON = getTexture("media/ui/ModManager/Icons/" .. FONT_HGT_SMALL .. "/Steam.png");
local ICON_SHIFT = FONT_HGT_SMALL + UI_BORDER_SPACING - 4;

local function isCollectionData(data)
    return type(data) == "table" and data.collection ~= nil
end

local function canForceActivate(model, modId, modData)
    return not modData.isActive
        and modData.isAvailable
        and modData.modId ~= "ModTemplate"
        and not modData.isHidden
        and (not ModListData:getModErrors(modId) or model:isProtected(modId))
end

local function setupStateButton(button)
    button.pulseBG = {r=Collections.PULSE_COLOR.r, g=Collections.PULSE_COLOR.g, b=Collections.PULSE_COLOR.b, a=0};
    button.baseBG = {r=0, g=0, b=0, a=1};

    Functions.PreHook.Add(button, "prerender", function(self)
        self.backgroundColor = self.pulse and self.pulseBG or self.baseBG;
        if self.pulse then
            local wave = (math.sin(getTimestampMs() / Collections.PULSE_PERIOD_MS) + 1) / 2;
            self.pulseBG.a = Collections.PULSE_ALPHA_MIN + Collections.PULSE_ALPHA_SPAN * wave;
        end
    end);

    local tooltip = nil;
    Functions.PostHook.Add(button, "prerender", function(self)
        local showTooltip = self.pulse and (self:isMouseOver() or self.joypadFocused);
        if showTooltip then
            if not tooltip then
                tooltip = ISToolTip:new();
                tooltip:initialise();
                tooltip:setOwner(self);
                tooltip:setVisible(false);
                tooltip:setAlwaysOnTop(true);
                tooltip.followMouse = true;
            end
            tooltip.description = self.tooltipDescription;
            if not tooltip:getIsVisible() then
                tooltip:addToUIManager();
                tooltip:setVisible(true);
            end
        elseif tooltip and tooltip:getIsVisible() then
            tooltip:setVisible(false);
            tooltip:removeFromUIManager();
        end
    end);
end

local function getSyncStates(model, collection)
    local states = Collections.getStates(collection, model:getActiveMods(), model.collectionMods);
    for i = #states, 1, -1 do
        if states[i].missingMods then
            table.remove(states, i);
        end
    end
    return states
end

local function applyPresetMods(panel, data)
    local model = panel.model;
    local modSet = {};
    for _, modID in ipairs(data) do
        modSet[modID] = true;
    end

    local availableMods = {};
    for modId, modData in pairs(model.mods) do
        if modSet[modId] then
            if not modData.isActive and modData.isAvailable then
                model:forceActivateMods(modData.modInfo, true, true, true);
            end
            availableMods[modId] = true;
        else
            if modData.isActive then
                model:forceActivateMods(modData.modInfo, false, true, true);
            end
        end
    end
    model:refreshMods();

    local modList = {};
    for _, id in ipairs(data) do
        if availableMods[id] then
            table.insert(modList, id);
        end
    end
    model:correctAndSaveModOrder(modList);

    local isMissedMods = false;
    local data2 = {};
    for _, k in ipairs(data) do
        if availableMods[k] == nil then
            isMissedMods = true;
            data2[k] = k;
        end
    end

    if isMissedMods then
        ModSelector.instance:setVisible(false);

        local w = 600;
        local h = 600;
        panel.missedModsPanel = ModSelector.MissedModsWindow:new(getCore():getScreenWidth()/2 - w/2, getCore():getScreenHeight() / 2 - h/2, w, h, data2);
        panel.missedModsPanel:initialise();
        panel.missedModsPanel:setAnchorRight(true);
        panel.missedModsPanel:setAnchorLeft(true);
        panel.missedModsPanel:setAnchorBottom(true);
        panel.missedModsPanel:setAnchorTop(true);
        panel.missedModsPanel:addToUIManager();
        panel.missedModsPanel:bringToTop();
    end
end

local function applyScopedCollectionOp(panel, combo, selected, scopedCollection)
    if not scopedCollection or selected == 1 then
        return
    end

    local model = panel.model;
    local resolved = ModOrderRules.resolve(scopedCollection, { activeMods = model:getActiveMods() });

    if selected == 2 then
        for _, modId in ipairs(scopedCollection.mods) do
            local modData = model.mods[modId];
            if modData and modData.isActive then
                model:forceActivateMods(modData.modInfo, false, true, true);
            end
        end
    elseif selected == 3 then
        for _, modId in ipairs(resolved.kept) do
            local modData = model.mods[modId];
            if modData and canForceActivate(model, modId, modData) and not model:isOptional(modId, scopedCollection) then
                model:forceActivateMods(modData.modInfo, true, true, true, true);
            end
        end
    end

    model:refreshMods();

    for i, opt in ipairs(combo.options) do
        if isCollectionData(opt.data) and opt.data.collection == scopedCollection then
            combo.selected = i;
            break;
        end
    end
end

local original_ISComboBoxPopup_doDrawItem = ISComboBoxPopup.doDrawItem;
function ISComboBoxPopup:doDrawItem(y, item, alt)
    local combo = self.parentCombo;
    local option = combo and combo.options and combo.options[item.index];
    if not isCollectionData(option and option.data) then
        return original_ISComboBoxPopup_doDrawItem(self, y, item, alt)
    end

    local originalWidth = self.width;
    self.width = originalWidth - ICON_SHIFT;
    local originalDrawText = self.drawText;
    self.drawText = function(elem, text, xx, yy, r, g, b, a, font)
        originalDrawText(elem, text, xx + ICON_SHIFT, yy, r, g, b, a, font);
    end
    local result = original_ISComboBoxPopup_doDrawItem(self, y, item, alt);
    self.drawText = originalDrawText;
    self.width = originalWidth;

    local iconSize = self.fontHgt;
    self:drawTextureScaled(STEAM_ICON, UI_BORDER_SPACING, y + (item.height - iconSize) / 2, iconSize, iconSize, 1, 1, 1, 1);
    return result
end

local original_ISComboBox_prerender = ISComboBox.prerender;
function ISComboBox:prerender()
    local option = self.options[self.selected];
    if not isCollectionData(option and option.data) then
        return original_ISComboBox_prerender(self)
    end

    local originalDrawText = self.drawText;
    self.drawText = function(elem, text, xx, yy, r, g, b, a, font)
        originalDrawText(elem, text, xx + ICON_SHIFT, yy, r, g, b, a, font);
    end
    original_ISComboBox_prerender(self);
    self.drawText = originalDrawText;

    local iconSize = getTextManager():getFontHeight(self.font);
    self:drawTextureScaled(STEAM_ICON, UI_BORDER_SPACING, (self.height - iconSize) / 2, iconSize, iconSize, 1, 1, 1, 1);
end

ModListPresets = ISPanelJoypad:derive("ModListPresets");

function ModListPresets:new(x, y, width, height, model)
    local o = ISPanelJoypad.new(self, x, y, width, height);
    o:noBackground();
    o.model = model;
    o.childrenLine = {};
    o.childrenIndex = 1;
    return o
end

function ModListPresets:createChildren()
    self.presetsButton = ISButton:new(0, 0, BUTTON_HGT, BUTTON_HGT, "", self, self.onPresetsButton);
    self.presetsButton.internal = "PRESETS";
    self.presetsButton:initialise();
    self.presetsButton:instantiate();
    self.presetsButton:setImage(getTexture("media/ui/ModManager/Icons/" .. FONT_HGT_SMALL .. "/Presets.png"));
    self.presetsButton:forceImageSize(FONT_HGT_SMALL, FONT_HGT_SMALL);
    self.presetsButton.borderColor = {r=0.5, g=0.5, b=0.5, a=1};
    self:addChild(self.presetsButton);

    self.presetCombo = ISComboBox:new(self.presetsButton:getRight() + 5, 0, math.min(math.floor(200 * FONT_HGT_SMALL / 16 + 0.5), self.width/2.0), BUTTON_HGT, self, self.choosePreset);
    self.presetCombo:initialise();
    self.presetCombo:addOptionWithData(getText("UI_mods_preset_choose"), "default");
    self.presetCombo:addOptionWithData(getText("UI_mods_preset_disableAll"), "default");
    self.presetCombo:addOptionWithData(getText("UI_mods_preset_enableAll"), "default");
    self.presetCombo:setAnchorLeft(true);
    self.presetCombo:setAnchorRight(false);
    self.presetCombo:setAnchorTop(false);
    self.presetCombo:setAnchorBottom(true);
    self.presetCombo:ignoreWidthChange();
    self.presetCombo:ignoreHeightChange();
    self:addChild(self.presetCombo);

    self.syncButton = ISButton:new(0, 0, 100, BUTTON_HGT, getText("UI_mods_preset_sync"), self, self.onSyncButton);
    self.syncButton.internal = "SYNC";
    self.syncButton:initialise();
    self.syncButton:instantiate();
    self.syncButton:setAnchorLeft(true);
    self.syncButton:setAnchorRight(false);
    self.syncButton:setAnchorTop(false);
    self.syncButton:setAnchorBottom(true);
    self.syncButton.borderColor = {r=1, g=1, b=1, a=0.1};
    self.syncButton:setFont(UIFont.Small);
    self.syncButton:ignoreWidthChange();
    self.syncButton:ignoreHeightChange();
    self:addChild(self.syncButton);
    self.syncButton:setWidthToTitle();
    self.syncButton:setX(self.presetCombo:getRight() + UI_BORDER_SPACING);
    self.syncButton:setVisible(false);
    setupStateButton(self.syncButton);

    self.updateButton = ISButton:new(0, 0, 100, BUTTON_HGT, getText("UI_mods_preset_update"), self, self.onUpdateButton);
    self.updateButton.internal = "UPDATE";
    self.updateButton:initialise();
    self.updateButton:instantiate();
    self.updateButton:setAnchorLeft(true);
    self.updateButton:setAnchorRight(false);
    self.updateButton:setAnchorTop(false);
    self.updateButton:setAnchorBottom(true);
    self.updateButton.borderColor = {r=1, g=1, b=1, a=0.1};
    self.updateButton:setFont(UIFont.Small);
    self.updateButton:ignoreWidthChange();
    self.updateButton:ignoreHeightChange();
    self:addChild(self.updateButton);
    self.updateButton:setWidthToTitle();
    self.updateButton:setX(self.syncButton:getRight() + UI_BORDER_SPACING);
    self.updateButton:setVisible(false);
    setupStateButton(self.updateButton);

    self.resetButton = ISButton:new(0, 0, 100, BUTTON_HGT, getText("UI_mods_preset_reset"), self, self.onResetButton);
    self.resetButton.internal = "RESET";
    self.resetButton:initialise();
    self.resetButton:instantiate();
    self.resetButton:setAnchorLeft(true);
    self.resetButton:setAnchorRight(false);
    self.resetButton:setAnchorTop(false);
    self.resetButton:setAnchorBottom(true);
    self.resetButton.borderColor = {r=1, g=1, b=1, a=0.1};
    self.resetButton:setFont(UIFont.Small);
    self.resetButton:ignoreWidthChange();
    self.resetButton:ignoreHeightChange();
    self:addChild(self.resetButton);
    self.resetButton:setWidthToTitle();
    self.resetButton:setX(self.updateButton:getRight() + UI_BORDER_SPACING);
    self.resetButton:setTooltip(getText("UI_mods_preset_reset_tooltip"));
    self.resetButton:setVisible(false);

    self.savePresetButton = ISButton:new(0, 0, 100, BUTTON_HGT, getText("UI_btn_save"), self, self.onPresetButton);
    self.savePresetButton.internal = "SAVE";
    self.savePresetButton:initialise();
    self.savePresetButton:instantiate();
    self.savePresetButton:setAnchorLeft(true);
    self.savePresetButton:setAnchorRight(false);
    self.savePresetButton:setAnchorTop(false);
    self.savePresetButton:setAnchorBottom(true);
    self.savePresetButton.borderColor = {r=1, g=1, b=1, a=0.1};
    self.savePresetButton:setFont(UIFont.Small);
    self.savePresetButton:ignoreWidthChange();
    self.savePresetButton:ignoreHeightChange();
    self:addChild(self.savePresetButton);
    self.savePresetButton:setWidthToTitle();
    self.savePresetButton:setX(self.presetCombo:getRight() + UI_BORDER_SPACING);

    self.delPresetButton = ISButton:new(0, 0, 100, BUTTON_HGT, getText("UI_btn_del"), self, self.onPresetButton);
    self.delPresetButton.internal = "DELETE";
    self.delPresetButton:initialise();
    self.delPresetButton:instantiate();
    self.delPresetButton:setAnchorLeft(true);
    self.delPresetButton:setAnchorRight(false);
    self.delPresetButton:setAnchorTop(false);
    self.delPresetButton:setAnchorBottom(true);
    self.delPresetButton.borderColor = {r=1, g=1, b=1, a=0.1};
    self.delPresetButton:setFont(UIFont.Small);
    self.delPresetButton:ignoreWidthChange();
    self.delPresetButton:ignoreHeightChange();
    self:addChild(self.delPresetButton);
    self.delPresetButton:setWidthToTitle();
    self.delPresetButton:setX(self.savePresetButton:getRight() + UI_BORDER_SPACING);
    self.delPresetButton:setEnable(false);

    self.sharePresetButton = ISButton:new(0, 0, 100, BUTTON_HGT, getText("UI_btn_share"), self, self.onPresetButton);
    self.sharePresetButton.internal = "SHARE";
    self.sharePresetButton:initialise();
    self.sharePresetButton:instantiate();
    self.sharePresetButton:setAnchorLeft(true);
    self.sharePresetButton:setAnchorRight(false);
    self.sharePresetButton:setAnchorTop(false);
    self.sharePresetButton:setAnchorBottom(true);
    self.sharePresetButton.borderColor = {r=1, g=1, b=1, a=0.1};
    self.sharePresetButton:setFont(UIFont.Small);
    self.sharePresetButton:ignoreWidthChange();
    self.sharePresetButton:ignoreHeightChange();
    self:addChild(self.sharePresetButton);
    self.sharePresetButton:setWidthToTitle();
    self.sharePresetButton:setX(self.delPresetButton:getRight() + UI_BORDER_SPACING);

    self.addPresetButton = ISButton:new(0, 0, 100, BUTTON_HGT, getText("UI_btn_add"), self, self.onPresetButton);
    self.addPresetButton.internal = "ADD";
    self.addPresetButton:initialise();
    self.addPresetButton:instantiate();
    self.addPresetButton:setAnchorLeft(true);
    self.addPresetButton:setAnchorRight(false);
    self.addPresetButton:setAnchorTop(false);
    self.addPresetButton:setAnchorBottom(true);
    self.addPresetButton.borderColor = {r=1, g=1, b=1, a=0.1};
    self.addPresetButton:setFont(UIFont.Small);
    self.addPresetButton:ignoreWidthChange();
    self.addPresetButton:ignoreHeightChange();
    self:addChild(self.addPresetButton);
    self.addPresetButton:setWidthToTitle();
    self.addPresetButton:setX(self.sharePresetButton:getRight() + UI_BORDER_SPACING);

    self.joypadIndexY = 1;
    self.joypadIndex = 1;
    self:insertNewLineOfButtons(self.presetsButton, self.presetCombo, self.syncButton, self.updateButton, self.resetButton, self.savePresetButton, self.delPresetButton, self.sharePresetButton, self.addPresetButton);
end

function ModListPresets:render()
    ISPanelJoypad.render(self);
    self:renderJoypadFocus();
end

function ModListPresets:addChild(child)
    ISPanelJoypad.addChild(self, child);
end

function ModListPresets:updateView()
    local temp = {};
    for i, option in ipairs(self.presetCombo.options) do
        if option.data == "default" then
            table.insert(temp, option);
        end
    end
    self.presetCombo.options = temp;

    local collections = Collections.getAll();
    local nameCounts = {};
    for _, collection in ipairs(collections) do
        nameCounts[collection.name] = (nameCounts[collection.name] or 0) + 1;
    end
    for _, collection in ipairs(collections) do
        local label = collection.name;
        if nameCounts[collection.name] > 1 then
            label = label .. " (" .. collection.ownerModID .. ")";
        end
        self.presetCombo:addOptionWithData(label, { collection = collection });
    end

    for name, data in pairs(self.parent.model.presets) do
        self.presetCombo:addOptionWithData(name, data);
    end

    self:refreshCollectionButtons();
end

function ModListPresets:setPresetButtonsVisible(visible)
    self.savePresetButton:setVisible(visible);
    self.delPresetButton:setVisible(visible);
    self.sharePresetButton:setVisible(visible);
    self.addPresetButton:setVisible(visible);
end

function ModListPresets:refreshCollectionButtons()
    local collection = self.model.currentCollection;
    local visible = collection ~= nil;
    self.syncButton:setVisible(visible);
    self.updateButton:setVisible(visible);
    self.resetButton:setVisible(visible);
    if not visible then
        return
    end

    local syncStates = getSyncStates(self.model, collection);
    self.syncButton.pulse = #syncStates > 0;
    self.syncButton:setEnable(#syncStates > 0);
    self.syncButton.tooltipDescription = Collections.getTooltip(syncStates, false);
    if #syncStates > 0 then
        local color = syncStates[1].color;
        self.syncButton.pulseBG.r = color.r;
        self.syncButton.pulseBG.g = color.g;
        self.syncButton.pulseBG.b = color.b;
        local hover = self.syncButton.backgroundColorMouseOver;
        hover.r = color.r;
        hover.g = color.g;
        hover.b = color.b;
        hover.a = 0.5;
    end

    local missingState = Collections.getMissingState(collection, self.model.collectionMods);
    self.updateButton.pulse = missingState ~= nil;
    self.updateButton:setEnable(missingState ~= nil);
    self.updateButton.tooltipDescription = missingState and Collections.getTooltip({ missingState }, false) or nil;
    if missingState then
        local color = missingState.color;
        self.updateButton.pulseBG.r = color.r;
        self.updateButton.pulseBG.g = color.g;
        self.updateButton.pulseBG.b = color.b;
        local hover = self.updateButton.backgroundColorMouseOver;
        hover.r = color.r;
        hover.g = color.g;
        hover.b = color.b;
        hover.a = 0.5;
    end
end

function ModListPresets:onSyncButton(button)
    local collection = self.model.currentCollection;
    if not collection then
        return
    end

    if #getSyncStates(self.model, collection) == 0 then
        return
    end

    self:applyCollection(collection);
end

function ModListPresets:onUpdateButton(button)
    local collection = self.model.currentCollection;
    if not collection then
        return
    end

    local missingState = Collections.getMissingState(collection, self.model.collectionMods);
    if not missingState then
        return
    end

    CollectionMissingWindow:open(collection, missingState);
end

function ModListPresets:onResetButton(button)
    if not self.model.currentCollection then
        return
    end

    self.presetCombo.selected = 1;
    self:choosePreset(self.presetCombo);
end

function ModListPresets:onPresetsButton(button)
    ModSelector.instance:setVisible(false);

    local screenW = getCore():getScreenWidth();
    local screenH = getCore():getScreenHeight();
    local width = math.max(700, screenW * 0.55);
    local height = math.max(575, screenH * 0.70);
    local x = (screenW - width) / 2;
    local y = (screenH - height) / 2;

    local selectedPresetName = nil;
    local selectedOption = self.presetCombo.options[self.presetCombo.selected];
    if selectedOption and self.model.presets[selectedOption.text] then
        selectedPresetName = selectedOption.text;
    end

    local window = ModPresetsWindow:new(x, y, width, height, self.model, self, selectedPresetName);
    window:initialise();
    window:instantiate();
    window:addToUIManager();
    window:bringToTop();
    window:setCapture(true);
    window.returnToUI = ModSelector.instance;

    if self.joyfocus then
        window.prevFocus = self;
        self.joyfocus.focus = window;
        updateJoypadFocus(self.joyfocus);
    end
end

function ModListPresets:loadPreset(data, name)
    self.parent.model.currentCollection = nil;
    self:setPresetButtonsVisible(true);

    applyPresetMods(self, data);

    self.presetCombo.selected = 1;
    if name then
        for i, opt in ipairs(self.presetCombo.options) do
            if opt.text == name then
                self.presetCombo.selected = i;
                break;
            end
        end
    end
end

function ModListPresets:onPresetButton(button)
    if button.internal == "SAVE" then
        local name = "New";
        if self.presetCombo.options[self.presetCombo.selected] and self.presetCombo.options[self.presetCombo.selected].data ~= "default" then
            name = self.presetCombo.options[self.presetCombo.selected].text or "New";
        end
        local modal = ISTextBox:new((getCore():getScreenWidth() / 2) - 140, (getCore():getScreenHeight() / 2) - 90, 280, 180, getText("UI_mods_SavePrompt"), name, self, self.onSavePreset);
        modal.backgroundColor.a = 0.9;
        modal:initialise();
        modal:setAlwaysOnTop(true);
        modal:setCapture(true);
        modal:setValidateFunction(self, self.onValidateSavePreset);
        modal:addToUIManager();
        modal:bringToTop();
        if self.joyfocus then
            modal.prevFocus = self;
            self.joyfocus.focus = modal;
            updateJoypadFocus(self.joyfocus);
        end
    end
    if button.internal == "DELETE" then
        local name = self.presetCombo.options[self.presetCombo.selected].text;

        local modal = ISModalDialog:new(getCore():getScreenWidth() / 2 - 175, getCore():getScreenHeight() / 2 - 75, 350, 150, getText("UI_btn_del") .. ": " .. name .. "?", true, self, self.onConfirmDeletePreset);
        modal:initialise();
        modal:addToUIManager();
        modal:bringToTop();
        modal.presetName = name;

        modal.yes:enableCancelColor();
        modal.no.backgroundColor = {r=0, g=0, b=0, a=1};
        modal.no.borderColor = {r=0.5, g=0.5, b=0.5, a=1};
        modal.no.backgroundColorMouseOver = {r=0.3, g=0.3, b=0.3, a=1};

        if self.joyfocus then
            modal.prevFocus = self;
            self.joyfocus.focus = modal;
            updateJoypadFocus(self.joyfocus);
        end
    end
    if button.internal == "SHARE" then
        local data = {};
        local modArray = self.model:getActiveMods():getMods();
        for i = 0, modArray:size()-1 do
            local mId = modArray:get(i);
            table.insert(data, mId);
        end

        local screenW = getCore():getScreenWidth();
        local screenH = getCore():getScreenHeight();
        local width = math.max(420, screenW * 0.35);
        local height = math.max(350, screenH * 0.4);
        local x = (screenW - width) / 2;
        local y = (screenH - height) / 2;

        local window = ModShareWindow:new(x, y, width, height, self.model, "ActiveMods", data);
        window:initialise();
        window:instantiate();
        window:addToUIManager();
        window:bringToTop();
        window:setCapture(true);
        window.returnToUI = ModSelector.instance;
        ModSelector.instance.exportWindow = window;
    end
    if button.internal == "ADD" then
        local modal = ISTextBox:new(getCore():getScreenWidth()/2 - 280/2, getCore():getScreenHeight() / 2 - 180/2, 280, 180, "Paste here mods preset text:", "", self, self.addSharedPreset);
        modal:initialise();
        modal:addToUIManager();
        if self.joyfocus then
            self.joyfocus.focus = modal;
            updateJoypadFocus(self.joyfocus);
        end
    end
end

function ModListPresets:addSharedPreset(button)
    self.model:addSharedPreset(button);
    if button.internal == "OK" then
        self:updateView();

        local line = button.parent.entry:getText();
        local presetName = line:match("^([^:]+):");
        if presetName then
            presetName = presetName:gsub("^%s*(.-)%s*$", "%1");
            for i, opt in ipairs(self.presetCombo.options) do
                if opt.text == presetName then
                    self.presetCombo.selected = i;
                    self:choosePreset(self.presetCombo);
                    break;
                end
            end
        end
    end
    if button.parent.joyfocus then
        button.parent.joyfocus.focus = self;
        updateJoypadFocus(button.parent.joyfocus);
    end
end

function ModListPresets:onConfirmDeletePreset(button)
    if button.internal == "YES" then
        local presetName = button.parent.presetName;
        self.parent.model.presets[presetName] = nil;
        self.parent.model:saveModDataToFile();
        self:updateView();
        self.presetCombo.selected = 1;
        self:choosePreset(self.presetCombo);
    end
    if button.parent.joyfocus then
        button.parent.joyfocus.focus = self;
        updateJoypadFocus(button.parent.joyfocus);
    end
end

function ModListPresets:onValidateSavePreset(text)
    return SandboxOptions.isValidPresetName(text)
end

function ModListPresets:onSavePreset(button)
    local modal = button.parent;
    if button.internal == "OK" then
        local name = button.parent.entry:getText();
        if SandboxOptions.isValidPresetName(name) then
            modal:destroy();
            local data = {};
            local modArray = self.model:getActiveMods():getMods();
            for i = 0, modArray:size()-1 do
                local mId = modArray:get(i);
                table.insert(data, mId);
            end
            self.parent.model.presets[name] = data;
            self.parent.model:saveModDataToFile();
            self:updateView();
            for i, opt in ipairs(self.presetCombo.options) do
                if opt.text == name then
                    self.presetCombo.selected = i;
                end
            end
            self:choosePreset(self.presetCombo);
        else
            modal:showErrorMessage(true, getText("Sandbox_PresetName_Error"));
        end
    elseif button.internal == "CANCEL" then
        modal:destroy();
    end
    if button.parent.joyfocus then
        button.parent.joyfocus.focus = self;
        updateJoypadFocus(button.parent.joyfocus);
    end
end

function ModListPresets:choosePreset(combo)
    local data = combo.options[combo.selected].data;
    local isCollection = isCollectionData(data);
    local scopedCollection = self.model.currentCollection;
    if isCollection then
        self.model.currentCollection = data.collection;
    elseif combo.selected == 1 or data ~= "default" then
        self.model.currentCollection = nil;
    else
        self.model.currentCollection = scopedCollection;
    end
    self:setPresetButtonsVisible(self.model.currentCollection == nil);
    if data == "default" then
        self.delPresetButton:setEnable(false);
        if combo.selected == 1 then
            self.model:refreshMods();
        elseif combo.selected == 2 and not scopedCollection then
            for _, modData in pairs(self.model.mods) do
                if modData.isActive and not self.model:isProtected(modData.modId) then
                    self.model:forceActivateMods(modData.modInfo, false, true, true);
                end
            end
            self.model:refreshMods();
        elseif combo.selected == 3 and not scopedCollection then
            for modId, modData in pairs(self.model.mods) do
                if canForceActivate(self.model, modId, modData) then
                    self.model:forceActivateMods(modData.modInfo, true, true, true);
                end
            end
            self.model:refreshMods();
        end

        applyScopedCollectionOp(self, combo, combo.selected, scopedCollection);
        return
    end

    if isCollection then
        self.delPresetButton:setEnable(false);
        self:applyCollection(data.collection);
        return
    end

    self.delPresetButton:setEnable(true);
    applyPresetMods(self, data);
end

function ModListPresets:applyCollection(collection)
    local model = self.model;
    Collections.applyCollectionOrder(collection, model:getActiveMods());
    model:refreshMods();
end

function ModListPresets:onGainJoypadFocus(joypadData)
    ISPanelJoypad.onGainJoypadFocus(self, joypadData);
    self:restoreJoypadFocus(joypadData);
end

function ModListPresets:onLoseJoypadFocus(joypadData)
    ISPanelJoypad.onLoseJoypadFocus(self, joypadData);
    self:clearJoypadFocus(joypadData);
end

function ModListPresets:onJoypadDown(button, joypadData)
    if button == Joypad.BButton and not self:isFocusOnControl() then
        joypadData.focus = self.parent;
        updateJoypadFocus(joypadData);
        return
    end
    ISPanelJoypad.onJoypadDown(self, button, joypadData);
end

Functions.PostHook.Add(ModSelector.Model, "reloadMods", function(self)
    local panel = self.view and self.view.presetPanel;
    local combo = panel and panel.presetCombo;
    if not combo then
        return
    end

    if self.isServerSettingsMods or self.loadGameFolder then
        if self.currentCollection ~= nil then
            self.currentCollection = nil;
            self:refreshMods();
        end
        combo.selected = 1;
        panel:setPresetButtonsVisible(true);
        return
    end

    local collection = Collections.getActiveCollection();

    self:setCollection(collection);
    panel:setPresetButtonsVisible(collection == nil);

    self:refreshMods();

    combo.selected = 1;
    if collection then
        for i, opt in ipairs(combo.options) do
            if isCollectionData(opt.data) and opt.data.collection == collection then
                combo.selected = i;
                break;
            end
        end
    end
end);