require "OptionScreens/LoadGameScreen"
require "ISUI/ISComboBox"
require "ISUI/ISScrollingListBox"

local FONT_HGT_SMALL = getTextManager():getFontHeight(UIFont.Small);
local FONT_HGT_MEDIUM = getTextManager():getFontHeight(UIFont.Medium);
local UI_BORDER_SPACING = 10;
local BUTTON_HGT = FONT_HGT_SMALL + 6;
local ENTRY_HGT = FONT_HGT_MEDIUM + 2 * 2;

local FAVORITES_FILE = "pz_loadscreen_favorites.cfg";
local STAR_UNSET_TEXTURE = getTexture("media/ui/inventoryPanes/FavouriteNo.png");
local STAR_SET_TEXTURE = getTexture("media/ui/inventoryPanes/FavouriteYes.png");

LoadGameScreen.favorites = {};

local function getStarRect(listbox, rowTop)
    local scrollBarOffset = listbox:isVScrollBarVisible() and 10 or 0;
    local x = listbox:getWidth() - UI_BORDER_SPACING - BUTTON_HGT - 1 - scrollBarOffset;
    local y = rowTop + (listbox.itemheight - BUTTON_HGT) / 2;
    return x, y
end

local function getStarHitItem(listbox, x, y)
    local row = listbox:rowAt(x, y);
    local listItem = listbox.items[row];
    if listItem == nil then
        return nil
    end
    local starX, starY = getStarRect(listbox, listbox:topOfItem(row));
    if x > starX and x < starX + BUTTON_HGT and y > starY and y < starY + BUTTON_HGT then
        return listItem
    end
    return nil
end

local function compareSaves(a, b)
    local favA = LoadGameScreen.favorites[a.text];
    local favB = LoadGameScreen.favorites[b.text];
    if favA ~= favB then
        return favA == true;
    end
    return (a.item.recentOrder or math.huge) < (b.item.recentOrder or math.huge);
end

function LoadGameScreen:loadFavorites()
    LoadGameScreen.favorites = {};

    local reader = getModStorage():reader(FAVORITES_FILE);
    if reader == nil then return end

    local line = reader:readLine();
    while line ~= nil do
        if line ~= "" then
            LoadGameScreen.favorites[line] = true;
        end
        line = reader:readLine();
    end
    reader:close();
end

function LoadGameScreen:saveFavorites()
    local writer = getModStorage():writer(FAVORITES_FILE);
    for dir in pairs(LoadGameScreen.favorites) do
        writer:write(dir .. "\n");
    end
    writer:close();
end

function LoadGameScreen:layoutChildren()
    local combo = self.gameModeCombo;
    local entry = self.searchEntry;

    combo:setHeight(ENTRY_HGT);
    entry:setHeight(ENTRY_HGT);

    combo:setX(self.filterLabel:getRight() + UI_BORDER_SPACING);
    self.searchLabel:setX(combo:getRight() + UI_BORDER_SPACING);
    entry:setX(self.searchLabel:getRight() + UI_BORDER_SPACING);
    entry:setWidth(self.width - entry.x - UI_BORDER_SPACING - 1);
end

function LoadGameScreen:updateGameModeCombo()
    local combo = self.gameModeCombo;
    local selectedMode = combo:getOptionData(combo.selected);

    combo:clear();
    combo:addOptionWithData(getText("UI_All"), "All");

    local modeSet = {};
    local modes = {};
    for _, save in pairs(self.listCache) do
        if not modeSet[save.gameMode] then
            modeSet[save.gameMode] = true;
            table.insert(modes, save.gameMode);
        end
    end
    table.sort(modes);

    for _, mode in ipairs(modes) do
        combo:addOptionWithData(getTextOrNull("IGUI_Gametime_" .. mode) or mode, mode);
    end

    combo.selected = 1;
    for i = 1, #combo.options do
        if combo:getOptionData(i) == selectedMode then
            combo.selected = i;
            break;
        end
    end

    combo:setWidthToOptions(100);
    self:layoutChildren();
end

function LoadGameScreen:onGameModeSelected()
    self:onSearchTextChange();
end

function LoadGameScreen:onSearchTextChange()
    local self = LoadGameScreen.instance;
    local text = string.lower(self.searchEntry:getInternalText());
    local mode = self.gameModeCombo:getOptionData(self.gameModeCombo.selected);

    self.listbox:clear();
    for k, v in pairs(self.listCache) do
        local modeMatch = mode == "All" or v.gameMode == mode;
        local textMatch = text == "" or string.find(string.lower(v.saveName), text, 1, true);
        if modeMatch and textMatch then
            self.listbox:addItem(k, v);
        end
    end
    self.listbox:sort(compareSaves);
end

function LoadGameScreen:drawMap(y, item, alt)
    local isMouseOver = self.mouseoverselected == item.index and not self:isMouseOverScrollBar();
    if self.selected == item.index then
        self:drawRect(0, y, self:getWidth(), self.itemheight-1, 0.3, 0.7, 0.35, 0.15);
    elseif isMouseOver then
        self:drawRect(1, y + 1, self:getWidth() - 2, item.height - 2, 0.95, 0.05, 0.05, 0.05);
    end

    local mode = getTextOrNull("IGUI_Gametime_" .. item.item.gameMode);
    if not mode then mode = item.item.gameMode end
    self:drawText(mode, 20, y + 5, 0.9, 0.9, 0.9, 0.9, UIFont.NewSmall);
    self:drawText(item.item.saveName, 20, y + 5 + FONT_HGT_SMALL, 0.9, 0.9, 0.9, 0.9, UIFont.NewLarge);
    self:drawRectBorder(0, y, self:getWidth(), self.itemheight-1, 0.5, self.borderColor.r, self.borderColor.g, self.borderColor.b);

    local starX, starY = getStarRect(self, y);
    local isFavorite = LoadGameScreen.favorites[item.text];
    local showStar = isFavorite or isMouseOver;

    if not item.item.playerAlive and self.parent.deadTexture then
        local tex = self.parent.deadTexture;
        local skullX = showStar and (starX - 10) or (self:getWidth() - 24);
        local dy = (self.itemheight - tex:getHeightOrig()) / 2;
        self:drawTexture(tex, skullX - tex:getWidthOrig(), y + dy, 1, 1, 1, 1);
    end

    if showStar then
        local mouseOverStar = isMouseOver
            and self:getMouseX() > starX and self:getMouseX() < starX + BUTTON_HGT
            and self:getMouseY() > starY and self:getMouseY() < starY + BUTTON_HGT;

        self.starFades = self.starFades or {};
        local starFade = self.starFades[item.text];
        if not starFade then
            starFade = UITransition.new();
            self.starFades[item.text] = starFade;
        end
        starFade:setFadeIn(mouseOverStar);
        starFade:update();
        local fraction = starFade:fraction();

        if isFavorite then
            if fraction > 0 then
                self:drawTextureScaled(STAR_UNSET_TEXTURE, starX, starY, BUTTON_HGT, BUTTON_HGT, fraction, 1, 1, 1);
            end
            self:drawTextureScaled(STAR_SET_TEXTURE, starX, starY, BUTTON_HGT, BUTTON_HGT, 1 - 0.75 * fraction, 1, 1, 1);
        else
            self:drawTextureScaled(STAR_UNSET_TEXTURE, starX, starY, BUTTON_HGT, BUTTON_HGT, 1, 1, 1, 1);
            if fraction > 0 then
                self:drawTextureScaled(STAR_SET_TEXTURE, starX, starY, BUTTON_HGT, BUTTON_HGT, 0.25 * fraction, 1, 1, 1);
            end
        end
    end

    self.itemheightoverride[item.text] = self.itemheight;

    y = y + self.itemheightoverride[item.text];

    return y
end

Functions.PostHook.Add(LoadGameScreen, "create", function(self)
    self:loadFavorites();

    local filterLabel = ISLabel:new(UI_BORDER_SPACING+1, self.startY, ENTRY_HGT, getText("UI_modselector_filter"), 1.0, 1.0, 1.0, 1.0, UIFont.Medium, true);
    self:addChild(filterLabel);
    self.filterLabel = filterLabel;

    local combo = ISComboBox:new(0, self.searchEntry.y, 100, ENTRY_HGT, self, self.onGameModeSelected);
    combo.font = UIFont.Medium;
    combo:initialise();
    combo:instantiate();
    self:addChild(combo);
    self.gameModeCombo = combo;

    local renameButton = self.configPanel.buttonRenameSavefile;
    local vanillaOnRenameSavefile = renameButton.onclick;
    renameButton.onclick = function(panel, button)
        local gameMode = panel.saveInfo.gameMode;
        local oldName = panel.saveInfo.saveName;
        local newName = panel.renameSavefileEntry:getText();

        vanillaOnRenameSavefile(panel, button);

        if panel.saveInfo.saveName ~= newName or newName == oldName then
            return
        end

        local oldDir = gameMode .. getFileSeparator() .. oldName;
        local newDir = gameMode .. getFileSeparator() .. newName;

        local saveInfo = self.listCache[oldDir];
        if saveInfo then
            self.listCache[oldDir] = nil;
            saveInfo.saveDir = newDir;
            self.listCache[newDir] = saveInfo;
        end
        panel.saveFolder = newDir;

        if MainScreen.latestSaveGameMode == gameMode and MainScreen.latestSaveWorld == oldName then
            MainScreen.latestSaveWorld = newName;
        end

        if LoadGameScreen.favorites[oldDir] then
            LoadGameScreen.favorites[oldDir] = nil;
            LoadGameScreen.favorites[newDir] = true;
            self:saveFavorites();
        end

        triggerEvent("OnRenameSave", gameMode, oldName, newName);

        self:onSearchTextChange();
        for i, item in ipairs(self.listbox.items) do
            if item.text == newDir then
                self.listbox.selected = i;
                self.listbox:ensureVisible(i);
                break;
            end
        end
    end

    local listbox = self.listbox;
    function listbox:onMouseDown(x, y)
        local listItem = getStarHitItem(self, x, y);
        if listItem then
            local selectedItem = self.items[self.selected];
            local dir = listItem.text;
            if LoadGameScreen.favorites[dir] then
                LoadGameScreen.favorites[dir] = nil;
            else
                LoadGameScreen.favorites[dir] = true;
            end
            self.parent:saveFavorites();
            self:sort(compareSaves);
            for i, item in ipairs(self.items) do
                if item == selectedItem then
                    self.selected = i;
                    break;
                end
            end
            self:ensureVisible(self.selected);
            return;
        end
        ISScrollingListBox.onMouseDown(self, x, y);
    end

    function listbox:onMouseDoubleClick(x, y)
        if getStarHitItem(self, x, y) then
            return;
        end
        ISScrollingListBox.onMouseDoubleClick(self, x, y);
    end

    self:layoutChildren();
end);

Functions.PostHook.Add(LoadGameScreen, "setSaveGamesList", function(self)
    local pruned = false;
    for dir in pairs(LoadGameScreen.favorites) do
        if not self.listCache[dir] then
            LoadGameScreen.favorites[dir] = nil;
            pruned = true;
        end
    end
    if pruned then
        self:saveFavorites();
    end

    for i, item in ipairs(self.listbox.items) do
        item.item.recentOrder = i;
    end

    self:updateGameModeCombo();
    self:onSearchTextChange();
end);

Functions.PostHook.Add(LoadGameScreen, "disableBtn", function(self)
    local sel = self.listbox.items[self.listbox.selected];
    local missingMaps = sel and sel.item and sel.item.mapsAvailable == false;
    self.playButton:setTooltip(missingMaps and getText("UI_LoadGameScreen_MissingMap_tooltip") or nil);
end);

local LoadGameScreen_onDeleteModalClick = LoadGameScreen.onDeleteModalClick;
function LoadGameScreen:onDeleteModalClick(button)
    local selectedItem = self.listbox.items[self.listbox.selected];

    LoadGameScreen_onDeleteModalClick(self, button);

    if button.internal ~= "YES" or selectedItem == nil then
        return
    end

    local dir = selectedItem.text;
    self.listCache[dir] = nil;

    local latestSaveDeleted = MainScreen.latestSaveGameMode == selectedItem.item.gameMode and MainScreen.latestSaveWorld == selectedItem.item.saveName;
    if latestSaveDeleted then
        MainScreen.latestSaveGameMode = nil;
        MainScreen.latestSaveWorld = nil;
        MainScreen.instance.latestSaveOption:setVisible(false);
    end

    triggerEvent("OnDeleteSave", selectedItem.item.gameMode, selectedItem.item.saveName);

    if LoadGameScreen.favorites[dir] then
        LoadGameScreen.favorites[dir] = nil;
        self:saveFavorites();
    end

    self:updateGameModeCombo();
    self:onSearchTextChange();

    local hasSaves = false;
    for _ in pairs(self.listCache) do
        hasSaves = true;
        break;
    end

    if hasSaves and not self:getIsVisible() then
        MainScreen.instance.soloScreen:setVisible(false);
        MainScreen.instance.loadOption:setVisible(true);
        if MainScreen.latestSaveGameMode and MainScreen.latestSaveWorld and not MainScreen.instance.continueDisabled then
            local latestDir = MainScreen.latestSaveGameMode .. getFileSeparator() .. MainScreen.latestSaveWorld;
            if self.listCache[latestDir] then
                MainScreen.instance.latestSaveOption:setVisible(true);
            end
        end
        self:setVisible(true, self.joyfocus);
    end
end

Functions.PostHook.Add(LoadGameScreen, "onResolutionChange", function(self)
    self:layoutChildren();
end);

LuaEventManager.AddEvent("OnDeleteSave");
LuaEventManager.AddEvent("OnRenameSave");