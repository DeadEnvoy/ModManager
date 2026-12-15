require "ISUI/ISPanelJoypad"
require "ISUI/ISScrollingListBox"
require "ISUI/ISTickBox"
require "ModManager/OptionScreens/MainScreen"
require "ModManager/OptionScreens/LoadGameScreen"
require "ModManager/OptionScreens/ModSelector/ModSelector"
require "ModManager/OptionScreens/ModSelector/ModSelectorModel"

SaveModsWindow = ISPanelJoypad:derive("SaveModsWindow");

local FONT_HGT_SMALL = getTextManager():getFontHeight(UIFont.Small);
local FONT_HGT_MEDIUM = getTextManager():getFontHeight(UIFont.Medium);
local FONT_HGT_LARGE = getTextManager():getFontHeight(UIFont.Large);
local BUTTON_HGT = FONT_HGT_SMALL + 6;
local UI_BORDER_SPACING = 10;
local JOYPAD_TEX_SIZE = 32;
local BUTTON_PADDING = JOYPAD_TEX_SIZE + UI_BORDER_SPACING * 2;
local WIDTH_RATIO = 0.7;
local HEIGHT_RATIO = 0.8;
local TEXT_SPACING = getTextManager():MeasureStringX(UIFont.Small, "  ");
local GHC = getCore():getGoodHighlitedColor();
local LIST_FADE_MIN_FRACTION = 0.5;

local function getModsList(activeMods)
    local mods = {};
    local list = activeMods:getMods();
    for i = 0, list:size() - 1 do
        table.insert(mods, list:get(i));
    end
    return mods
end

local function modListsDiffer(saveMods, playerMods)
    if #saveMods ~= #playerMods then
        return true
    end
    for i = 1, #saveMods do
        if saveMods[i] ~= playerMods[i] then
            return true
        end
    end
    return false
end

local function getSaveMapMap(saveItem)
    local map = {};
    if saveItem.mapName then
        for _, dir in ipairs(luautils.split(saveItem.mapName, ";")) do
            map[dir:trim()] = true;
        end
    end
    return map
end

local function getMapDirs(activeMods)
    local mapGroups = MapGroups.new();
    mapGroups:createGroups(activeMods, true, true);
    return mapGroups:getAllMapsInOrder()
end

local function getVanillaMapDirs()
    local probe = ActiveMods.new("SaveModsProbe");
    local mapGroups = MapGroups.new();
    mapGroups:createGroups(probe, true, true);
    return mapGroups:getAllMapsInOrder()
end

local function getModDisplayName(modID)
    local modInfo = getModInfoByID(modID);
    local name = modInfo and modInfo:getName();
    return (name and name ~= "") and name or modID
end

local function computeGates(saveItem)
    local saveMapMap = getSaveMapMap(saveItem);
    local saveMods = getModsList(saveItem.activeMods);
    local playerMods = getModsList(ActiveMods.getById("default"));
    local playerMapDirs = getMapDirs(ActiveMods.getById("default"));
    local vanillaMapDirs = getVanillaMapDirs();

    local saveSet = {};
    for _, modID in ipairs(saveMods) do
        saveSet[modID] = true;
    end
    local playerSet = {};
    for _, modID in ipairs(playerMods) do
        playerSet[modID] = true;
    end

    local hasChangedMods = false;
    for _, modID in ipairs(saveMods) do
        if not playerSet[modID] then
            hasChangedMods = true;
        end
    end
    for _, modID in ipairs(playerMods) do
        if not saveSet[modID] then
            hasChangedMods = true;
        end
    end

    local playerMapsOk = true;
    for dir in pairs(saveMapMap) do
        if not playerMapDirs:contains(dir) then
            playerMapsOk = false;
        end
    end

    local noNewMaps = true;
    for i = 0, playerMapDirs:size() - 1 do
        local dir = playerMapDirs:get(i);
        if not saveMapMap[dir] and not vanillaMapDirs:contains(dir) then
            noNewMaps = false;
        end
    end

    return {
        saveMods = saveMods,
        playerMods = playerMods,
        saveSet = saveSet,
        playerSet = playerSet,
        hasChangedMods = hasChangedMods,
        syncAllowed = playerMapsOk and noNewMaps,
    }
end

local function restoreMainMenuJoypadFocus(window)
    local joypadData = window.joyfocus or JoypadState.getMainMenuJoypad();
    if joypadData then
        joypadData.focus = MainScreen.instance;
        updateJoypadFocus(joypadData);
    end
end

local function setActionButtonEnabled(button, allowed, disabledTooltip)
    if allowed then
        button:setEnable(true);
        button:setTooltip(nil);
    else
        button:setEnable(false);
        button:enableDisabledColor();
        button:setTooltip(disabledTooltip);
    end
end

function SaveModsWindow:initialise()
    ISPanelJoypad.initialise(self);
    SaveModsWindow.instance = self;
    self:createChildren();
    self.resolutionChangeHandler = function(...)
        local neww = select(3, ...);
        local newh = select(4, ...);
        self:onResolutionChange(neww, newh);
    end
    Events.OnResolutionChange.Add(self.resolutionChangeHandler);
end

function SaveModsWindow:createChildren()
    self.backButton = ISButton:new(0, 0, 10, BUTTON_HGT, getText("UI_btn_back"), self, self.onOptionMouseDown);
    self.backButton.internal = "BACK";
    self.backButton:initialise();
    self.backButton:instantiate();
    self.backButton:enableCancelColor();
    self.backButton:setFont(UIFont.Small);
    self:addChild(self.backButton);

    self.loadFromSaveButton = ISButton:new(0, 0, 10, BUTTON_HGT, getText("UI_mods_LoadFromSave"), self, self.onOptionMouseDown);
    self.loadFromSaveButton.internal = "LOADFROMSAVE";
    self.loadFromSaveButton:initialise();
    self.loadFromSaveButton:instantiate();
    self.loadFromSaveButton:enableAcceptColor();
    self.loadFromSaveButton:setFont(UIFont.Small);
    self.loadFromSaveButton:setSound("activate", nil);
    self:addChild(self.loadFromSaveButton);

    self.syncAndLoadButton = ISButton:new(0, 0, 10, BUTTON_HGT, getText("UI_mods_SyncAndLoad"), self, self.onOptionMouseDown);
    self.syncAndLoadButton.internal = "SYNCANDLOAD";
    self.syncAndLoadButton:initialise();
    self.syncAndLoadButton:instantiate();
    self.syncAndLoadButton:enableBlueColor();
    self.syncAndLoadButton:setFont(UIFont.Small);
    self.syncAndLoadButton:setSound("activate", nil);
    self:addChild(self.syncAndLoadButton);

    local tickboxWidth = BUTTON_HGT + UI_BORDER_SPACING + getTextManager():MeasureStringX(UIFont.Small, getText("UI_mods_ShowChangedMods"));
    self.changedModsTickbox = ISTickBox:new(0, 0, tickboxWidth, BUTTON_HGT, "", self, self.onChangedModsTickbox);
    self.changedModsTickbox:initialise();
    self.changedModsTickbox:instantiate();
    self.changedModsTickbox:addOption(getText("UI_mods_ShowChangedMods"));
    self:addChild(self.changedModsTickbox);

    self.saveModsHeader = ISLabel:new(0, 0, FONT_HGT_MEDIUM, getText("UI_mods_SaveModsColumn"), 1, 1, 1, 1, UIFont.Medium, true);
    self.saveModsHeader:initialise();
    self:addChild(self.saveModsHeader);

    self.activeModsHeader = ISLabel:new(0, 0, FONT_HGT_MEDIUM, getText("UI_mods_ActiveModsColumn"), 1, 1, 1, 1, UIFont.Medium, true);
    self.activeModsHeader:initialise();
    self:addChild(self.activeModsHeader);

    self.saveList = ISScrollingListBox:new(0, 0, 10, 10);
    self.saveList:initialise();
    self.saveList:instantiate();
    self.saveList.drawBorder = true;
    self.saveList.itemheight = BUTTON_HGT;
    self.saveList:setFont("Medium", 4);
    self.saveList.doDrawItem = self.drawModItem;
    self.saveList.render = self.renderSaveModsList;
    self.saveList.fade = UITransition.new();
    self:addChild(self.saveList);

    self.activeList = ISScrollingListBox:new(0, 0, 10, 10);
    self.activeList:initialise();
    self.activeList:instantiate();
    self.activeList.drawBorder = true;
    self.activeList.itemheight = BUTTON_HGT;
    self.activeList:setFont("Medium", 4);
    self.activeList.doDrawItem = self.drawModItem;
    self.activeList.render = self.renderFadingList;
    self.activeList.fade = UITransition.new();
    self:addChild(self.activeList);

    self:fillLists();
    self:updateButtons();
    self:layoutChildren();

    self:insertNewLineOfButtons(self.backButton, self.changedModsTickbox, self.syncAndLoadButton, self.loadFromSaveButton);
    self.joypadIndexY = 1;
    self.joypadIndex = 1;
    self.joypadButtons = self.joypadButtonsY[self.joypadIndexY];
end

function SaveModsWindow:layoutChildren()
    local btnWidthBack = BUTTON_PADDING + getTextManager():MeasureStringX(UIFont.Small, getText("UI_btn_back"));
    local btnWidthLoad = BUTTON_PADDING + getTextManager():MeasureStringX(UIFont.Small, getText("UI_mods_LoadFromSave"));
    local btnWidthSync = BUTTON_PADDING + getTextManager():MeasureStringX(UIFont.Small, getText("UI_mods_SyncAndLoad"));

    local buttonY = self.height - BUTTON_HGT - UI_BORDER_SPACING - 1;

    self.backButton:setX(UI_BORDER_SPACING + 1);
    self.backButton:setY(buttonY);
    self.backButton:setWidth(btnWidthBack);

    self.changedModsTickbox:setX(self.backButton:getRight() + UI_BORDER_SPACING);
    self.changedModsTickbox:setY(buttonY);

    self.loadFromSaveButton:setX(self.width - btnWidthLoad - UI_BORDER_SPACING - 1);
    self.loadFromSaveButton:setY(buttonY);
    self.loadFromSaveButton:setWidth(btnWidthLoad);

    self.syncAndLoadButton:setX(self.loadFromSaveButton.x - btnWidthSync - UI_BORDER_SPACING);
    self.syncAndLoadButton:setY(buttonY);
    self.syncAndLoadButton:setWidth(btnWidthSync);

    local colHeaderY = UI_BORDER_SPACING + 1 + FONT_HGT_LARGE + UI_BORDER_SPACING;
    local listsTop = colHeaderY + FONT_HGT_MEDIUM + UI_BORDER_SPACING;
    local listWidth = (self.width - UI_BORDER_SPACING * 3 - 1) / 2;

    self.saveModsHeader:setX(UI_BORDER_SPACING + 1);
    self.saveModsHeader:setY(colHeaderY);

    self.activeModsHeader:setX(UI_BORDER_SPACING + 1 + listWidth + UI_BORDER_SPACING);
    self.activeModsHeader:setY(colHeaderY);

    self.saveList:setX(UI_BORDER_SPACING + 1);
    self.saveList:setY(listsTop);

    self.saveList:setWidth(listWidth);
    self.saveList:setHeight(self.backButton.y - listsTop - UI_BORDER_SPACING);

    self.activeList:setX(self.saveList:getRight() + UI_BORDER_SPACING);
    self.activeList:setY(listsTop);
    self.activeList:setWidth(listWidth);
    self.activeList:setHeight(self.saveList.height);
end

function SaveModsWindow:onResolutionChange(neww, newh)
    self:setWidth(neww * WIDTH_RATIO);
    self:setHeight(newh * HEIGHT_RATIO);
    self:setX((neww - self.width) / 2);
    self:setY((newh - self.height) / 2);
    self:layoutChildren();
end

function SaveModsWindow:onGainJoypadFocus(joypadData)
    ISPanelJoypad.onGainJoypadFocus(self, joypadData);
    self:setISButtonForB(self.backButton);
end

function SaveModsWindow:fillLists()
    self.saveList:clear();
    self.activeList:clear();

    local showChangedOnly = self.changedModsTickbox:isSelected(1) and not self.filterIgnored;
    local saveSet = self.gates.saveSet;
    local playerSet = self.gates.playerSet;

    local saveOrder = {};
    local n = 0;
    for _, modID in ipairs(self.gates.saveMods) do
        if playerSet[modID] then
            n = n + 1;
            saveOrder[modID] = n;
        end
    end
    local playerOrder = {};
    n = 0;
    for _, modID in ipairs(self.gates.playerMods) do
        if saveSet[modID] then
            n = n + 1;
            playerOrder[modID] = n;
        end
    end

    for _, modID in ipairs(self.gates.saveMods) do
        if not showChangedOnly or not playerSet[modID] then
            local modInfo = getModInfoByID(modID);
            local item = self.saveList:addItem(getModDisplayName(modID), modID);
            item.category = ModSelector.instance.model:getCategory(modID);
            item.notEnabled = not playerSet[modID] and modInfo ~= nil;
            item.missing = not playerSet[modID] and not item.notEnabled;
            item.misplaced = playerSet[modID] and saveOrder[modID] ~= playerOrder[modID];
        end
    end
    for _, modID in ipairs(self.gates.playerMods) do
        if not showChangedOnly or not saveSet[modID] then
            local item = self.activeList:addItem(getModDisplayName(modID), modID);
            item.category = ModSelector.instance.model:getCategory(modID);
            item.newMod = not saveSet[modID];
            item.misplaced = saveSet[modID] and saveOrder[modID] ~= playerOrder[modID];
        end
    end
end

function SaveModsWindow:onChangedModsTickbox()
    self:fillLists();
end

function SaveModsWindow:updateButtons()
    setActionButtonEnabled(self.syncAndLoadButton, self.gates.syncAllowed, getText("UI_mods_SyncAndLoadDisabled"));
    self.changedModsTickbox:disableOption(getText("UI_mods_ShowChangedMods"), not self.gates.hasChangedMods);
end

function SaveModsWindow:drawModItem(y, item, alt)
    self:drawRectBorder(0, y, self:getWidth(), self.itemheight - 1, 0.5, self.borderColor.r, self.borderColor.g, self.borderColor.b);

    if self.selected == item.index then
        self:drawRect(0, y, self:getWidth(), self.itemheight - 1, 0.3, 0.7, 0.35, 0.15);
    elseif self.mouseoverselected == item.index and not self:isMouseOverScrollBar() then
        self:drawRect(1, y + 1, self:getWidth() - 2, item.height - 4, 0.95, 0.05, 0.05, 0.05);
    end

    local r, g, b = 0.9, 0.9, 0.9;
    if item.missing then
        r, g, b = 1.0, 0.2, 0.2;
    elseif item.notEnabled then
        r, g, b = GHC:getR(), GHC:getG(), GHC:getB();
    elseif item.newMod then
        r, g, b = 0.2, 0.8, 1.0;
    elseif item.misplaced then
        r, g, b = 0.9, 0.45, 0.0;
    end

    local dy = (self.itemheight - getTextManager():getFontFromEnum(self.font):getLineHeight()) / 2;
    self:drawText(item.text, 8, y + dy, r, g, b, 0.9, self.font);

    if item.category then
        local categoryText = "[" .. getText("UI_modinfopanel_Category_" .. item.category) .. "]";
        local catX = 8 + getTextManager():MeasureStringX(self.font, item.text) + TEXT_SPACING;
        local catPadY = (self.itemheight - FONT_HGT_SMALL) / 2;
        self:drawText(categoryText, catX, y + catPadY, 0.6, 0.6, 0.6, 0.9, UIFont.Small);
    end

    return y + item.height
end

function SaveModsWindow:renderFadingList()
    if self.fadeAlpha < 1 then
        self:drawRect(0, -self:getYScroll(), self.width, self.height, 1 - self.fadeAlpha, 0, 0, 0);
    end
    ISScrollingListBox.render(self);
end

function SaveModsWindow:renderSaveModsList()
    if #self.items == 0 then
        local text = getText("UI_LoadGameScreen_NoMods");
        local textWidth = getTextManager():MeasureStringX(UIFont.Small, text);
        local textHeight = getTextManager():MeasureStringY(UIFont.Small, text);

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

        self:drawText(text, x, y, 1.0, 1.0, 1.0, 1.0, UIFont.Small);
    end
    SaveModsWindow.renderFadingList(self);
end

function SaveModsWindow:onOptionMouseDown(button)
    if button.internal == "BACK" then
        self:close();
        if self.returnToUI == MainScreen.instance then
            MainScreen.instance.bottomPanel:setVisible(true);
            restoreMainMenuJoypadFocus(self);
        else
            self.returnToUI:setVisible(true, self.joyfocus);
        end
        return;
    end

    MainScreen.instance.bottomPanel:setVisible(true);
    restoreMainMenuJoypadFocus(self);

    if button.internal == "LOADFROMSAVE" then
        self:close();
        MainScreen.continueLatestSave(self.gameMode, self.saveName);
        return;
    end

    if button.internal == "SYNCANDLOAD" then
        self:close();
        ActiveMods.getById("currentGame"):copyFrom(ActiveMods.getById("default"));
        local shim = {
            saveModDataToFile = function() end,
            getActiveMods = function() return ActiveMods.getById("currentGame") end,
            loadGameFolder = self.saveDir,
        };
        ModSelector.vanillaAcceptChanges(shim);
        LoadGameScreen.instance:setVisible(false);
        MainScreen.continueLatestSave(self.gameMode, self.saveName);
        return;
    end
end

function SaveModsWindow:close()
    if self.resolutionChangeHandler then
        Events.OnResolutionChange.Remove(self.resolutionChangeHandler);
        self.resolutionChangeHandler = nil;
    end
    SaveModsWindow.instance = nil;
    self:setVisible(false);
    self:detachFromParent();
end

function SaveModsWindow:onKeyRelease(key)
    if key == Keyboard.KEY_ESCAPE then
        self.backButton:forceClick();
        return;
    end
    if key == Keyboard.KEY_RETURN and self.loadFromSaveButton:isEnabled() then
        self.loadFromSaveButton:forceClick();
    end
end

function SaveModsWindow:updateListFade(list, hovering)
    list.fade:setFadeIn(hovering);
    list.fade:update();
    list.fadeAlpha = 1 - (1 - LIST_FADE_MIN_FRACTION) * list.fade:fraction();
end

function SaveModsWindow:isActionButtonHovered(button)
    return button.mouseOver and button:isMouseOver() and button.enable
end

function SaveModsWindow:isOverActionButtonsZone()
    if not self.changedModsTickbox:isSelected(1) then
        return false
    end
    local mx, my = self:getMouseX(), self:getMouseY();
    return mx >= self.syncAndLoadButton.x
        and mx < self.loadFromSaveButton:getRight()
        and my >= self.syncAndLoadButton.y
        and my < self.syncAndLoadButton.y + BUTTON_HGT
end

function SaveModsWindow:prerender()
    ISPanelJoypad.prerender(self);
    self:drawTextCentre(getText("UI_mods_SaveModsTitle"), self.width / 2, UI_BORDER_SPACING + 1, 1, 1, 1, 1, UIFont.Large);

    local syncHover = self:isActionButtonHovered(self.syncAndLoadButton);
    local loadHover = self:isActionButtonHovered(self.loadFromSaveButton);
    self:updateListFade(self.saveList, syncHover);
    self:updateListFade(self.activeList, loadHover);

    local filterIgnored = (self.filterIgnored and self:isOverActionButtonsZone()) or ((syncHover or loadHover) and self.changedModsTickbox:isSelected(1));
    if filterIgnored ~= self.filterIgnored then
        self.filterIgnored = filterIgnored;
        self:fillLists();
    end
end

function SaveModsWindow:render()
    ISPanelJoypad.render(self);
    self:renderJoypadFocus();
end

function SaveModsWindow:new(x, y, width, height, gates, gameMode, saveName, saveDir)
    local o = ISPanelJoypad.new(self, x, y, width, height);
    o.borderColor = {r=1, g=1, b=1, a=0.2};
    o.backgroundColor = {r=0, g=0, b=0, a=0.9};
    o.gates = gates;
    o.gameMode = gameMode;
    o.saveName = saveName;
    o.saveDir = saveDir;
    o.filterIgnored = false;
    return o
end

local function getFullSaveDir(gameMode, saveName)
    return gameMode .. getFileSeparator() .. saveName
end

local function getSaveListItem(gameMode, saveName)
    local loadScreen = LoadGameScreen.instance;
    local key = getFullSaveDir(gameMode, saveName);
    if not loadScreen.listCache or not loadScreen.listCache[key] then
        loadScreen:setSaveGamesList();
    end
    return loadScreen.listCache[key]
end

local function getDiffSaveItem(gameMode, saveName)
    if gameMode == "Multiplayer" then
        return nil
    end
    if SaveModsWindow.instance and SaveModsWindow.instance:isReallyVisible() then
        return nil
    end
    local saveItem = getSaveListItem(gameMode, saveName);
    if not saveItem or not saveItem.activeMods then
        return nil
    end
    if not modListsDiffer(getModsList(saveItem.activeMods), getModsList(ActiveMods.getById("default"))) then
        return nil
    end
    return saveItem
end

local function openSaveModsWindow(gameMode, saveName, saveItem, returnToUI)
    local saveDir = getFullSaveDir(gameMode, saveName);
    local screenW = getCore():getScreenWidth();
    local screenH = getCore():getScreenHeight();
    local width = screenW * WIDTH_RATIO;
    local height = screenH * HEIGHT_RATIO;
    if returnToUI == MainScreen.instance then
        MainScreen.instance.bottomPanel:setVisible(false);
    else
        returnToUI:setVisible(false);
    end
    local window = SaveModsWindow:new((screenW - width) / 2, (screenH - height) / 2, width, height, computeGates(saveItem), gameMode, saveName, saveDir);
    window.returnToUI = returnToUI;
    window:initialise();
    window:instantiate();
    MainScreen.instance:addChild(window);
    window:setVisible(true, JoypadState.getMainMenuJoypad());
end

local original_clickPlay = LoadGameScreen.clickPlay
function LoadGameScreen:clickPlay()
    local sel = self.listbox.items[self.listbox.selected];
    if sel then
        local saveItem = getDiffSaveItem(sel.item.gameMode, sel.item.saveName);
        if saveItem then
            openSaveModsWindow(sel.item.gameMode, sel.item.saveName, saveItem, LoadGameScreen.instance);
            return;
        end
    end
    original_clickPlay(self);
end

local original_onMenuItemMouseDownMainMenu = MainScreen.onMenuItemMouseDownMainMenu
function MainScreen.onMenuItemMouseDownMainMenu(item, x, y)
    if item.internal == "LATESTSAVE" then
        if MainScreen.instance.delay > 0 or MainScreen.instance.tutorialButton or MainScreen.instance.checkSavefileModal then
            return
        end
        local saveItem = getDiffSaveItem(MainScreen.latestSaveGameMode, MainScreen.latestSaveWorld);
        if saveItem then
            openSaveModsWindow(MainScreen.latestSaveGameMode, MainScreen.latestSaveWorld, saveItem, MainScreen.instance);
            return
        end
    end
    original_onMenuItemMouseDownMainMenu(item, x, y);
end

local function latestSaveHasMissingMaps(gameMode, saveName)
    if not (gameMode and saveName) or gameMode == "Multiplayer" then
        return false
    end
    local saveItem = getSaveInfo(gameMode .. getFileSeparator() .. saveName);
    if not saveItem or not saveItem.mapName then
        return false
    end
    local saveMapDirs = getMapDirs(saveItem.activeMods or ActiveMods.getById("default"));
    for dir in pairs(getSaveMapMap(saveItem)) do
        if not saveMapDirs:contains(dir) then
            return true
        end
    end
    return false
end

Functions.PostHook.Add(MainScreen, "getLatestSave", function(self)
    if self.inGame or not latestSaveHasMissingMaps(MainScreen.latestSaveGameMode, MainScreen.latestSaveWorld) then
        return
    end
    MainScreen.latestSaveGameMode = nil;
    MainScreen.latestSaveWorld = nil;
end);

local original_MainScreen_onKeyRelease = MainScreen.onKeyRelease
function MainScreen:onKeyRelease(key)
    if SaveModsWindow.instance and SaveModsWindow.instance:isReallyVisible() then
        SaveModsWindow.instance:onKeyRelease(key);
        return
    end
    original_MainScreen_onKeyRelease(self, key);
end

local original_displayCheckSavefileModal = MainScreen.displayCheckSavefileModal
function MainScreen.displayCheckSavefileModal(text, fatal, activeMods, ...)
    if not fatal and activeMods and #MainScreen.getMissingMods(activeMods) > 0 then
        MainScreen.onCheckSavefileModalClick(nil, { internal = "YES" });
        return
    end
    original_displayCheckSavefileModal(text, fatal, activeMods, ...);
end