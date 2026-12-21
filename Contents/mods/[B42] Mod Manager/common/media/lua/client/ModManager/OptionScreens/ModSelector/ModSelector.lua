require "ISUI/ISPanelJoypad"
require "OptionScreens/ModSelector/ModSelector"
require "ModManager/OptionScreens/MainScreen"

local MLOS_sorting = require("OptionScreens/ModSelector/MLOS_sorting");
local ModOrderRules = require("ModManager/Util/ModOrderRules");
local Collections = require("ModManager/Util/Collections");
local RestartChecker = require("ModManager/System/RestartChecker");

local FONT_HGT_SMALL = getTextManager():getFontHeight(UIFont.Small);
local FONT_HGT_LARGE = getTextManager():getFontHeight(UIFont.Large);
local UI_BORDER_SPACING = 10;
local BUTTON_HGT = FONT_HGT_SMALL + 6;
local JOYPAD_TEX_SIZE = 32;
local BUTTON_PADDING = JOYPAD_TEX_SIZE + UI_BORDER_SPACING * 2;

function ISButton:enableBlueColor()
    local r, g, b = 0.168, 0.615, 0.952;
    self:setBackgroundRGBA(r, g, b, 0.25);
    self:setBackgroundColorMouseOverRGBA(r, g, b, 0.50);
    self:setBorderRGBA(r, g, b, 1);
end

local original_onKeyRelease = MainScreen.onKeyRelease;
function MainScreen:onKeyRelease(key)
    if ModPresetsWindow and ModPresetsWindow.instance and ModPresetsWindow.instance:isReallyVisible() then
        ModPresetsWindow.instance:onKeyRelease(key);
        return
    end

    if ModOptionsScreen and ModOptionsScreen.instance and ModOptionsScreen.instance:isReallyVisible() then
        ModOptionsScreen.instance:onKeyRelease(key);
        return
    end

    if ModSelector.instance and ModSelector.instance:isReallyVisible() then
        ModSelector.instance:onKeyRelease(key);
        return
    end

    original_onKeyRelease(self, key);
end

function ModSelector:create()
    local listY = UI_BORDER_SPACING * 2 + math.max(FONT_HGT_LARGE, BUTTON_HGT) + 1;
    local listHgt = self.height - listY - BUTTON_HGT - UI_BORDER_SPACING * 2 - 1;
    self.modListPanel = ModSelector.ModListPanel:new(UI_BORDER_SPACING + 1, listY, self.width / 2 - UI_BORDER_SPACING,
        listHgt, self.model);
    self.modListPanel:initialise();
    self.modListPanel:instantiate();
    self.modListPanel:setAnchorLeft(true);
    self.modListPanel:setAnchorRight(true);
    self.modListPanel:setAnchorTop(true);
    self.modListPanel:setAnchorBottom(true);
    self:addChild(self.modListPanel);

    local left = self.modListPanel:getRight() + UI_BORDER_SPACING;
    local top = self.modListPanel:getY();
    self.modInfoPanel = ModInfoPanel:new(left, top, self.width - UI_BORDER_SPACING - left - 1, self.modListPanel.height);
    self.modInfoPanel:setAnchorBottom(true);
    self:addChild(self.modInfoPanel);
    self.modInfoPanel:setVisible(false);

    local btnWidth = BUTTON_PADDING + getTextManager():MeasureStringX(UIFont.Small, getText("UI_btn_back"));
    self.backButton = ISButton:new(UI_BORDER_SPACING + 1, self.height - BUTTON_HGT - UI_BORDER_SPACING - 1, btnWidth,
        BUTTON_HGT, getText("UI_btn_back"), self, ModSelector.onBackMouseDown);
    self.backButton.internal = "BACK";
    self.backButton:initialise();
    self.backButton:instantiate();
    self.backButton:setAnchorLeft(true);
    self.backButton:setAnchorRight(false);
    self.backButton:setAnchorTop(false);
    self.backButton:setAnchorBottom(true);
    self.backButton:enableCancelColor();
    self.backButton:setFont(UIFont.Small);
    self.backButton:ignoreWidthChange();
    self.backButton:ignoreHeightChange();
    self:addChild(self.backButton);

    local presetWidth = self.modListPanel:getRight() - self.backButton:getRight() - UI_BORDER_SPACING;
    self.presetPanel = ModListPresets:new(self.backButton:getRight() + UI_BORDER_SPACING, self.backButton.y, presetWidth,
        BUTTON_HGT, self.model);
    self.presetPanel:setAnchorLeft(true);
    self.presetPanel:setAnchorRight(false);
    self.presetPanel:setAnchorTop(false);
    self.presetPanel:setAnchorBottom(true);
    self.presetPanel:ignoreWidthChange();
    self.presetPanel:ignoreHeightChange();
    self:addChild(self.presetPanel);

    btnWidth = BUTTON_PADDING + getTextManager():MeasureStringX(UIFont.Small, getText("UI_btn_accept"));
    self.acceptButton = ISButton:new(self.width - UI_BORDER_SPACING - btnWidth - 1, self.backButton.y, btnWidth,
        BUTTON_HGT, getText("UI_btn_accept"), self, ModSelector.onOptionMouseDown);
    self.acceptButton.internal = "ACCEPT";
    self.acceptButton:initialise();
    self.acceptButton:instantiate();
    self.acceptButton:setAnchorLeft(false);
    self.acceptButton:setAnchorRight(true);
    self.acceptButton:setAnchorTop(false);
    self.acceptButton:setAnchorBottom(true);
    self.acceptButton:enableAcceptColor();
    self.acceptButton:setFont(UIFont.Small);
    self.acceptButton:ignoreWidthChange();
    self.acceptButton:ignoreHeightChange();
    self:addChild(self.acceptButton);

    btnWidth = BUTTON_PADDING + getTextManager():MeasureStringX(UIFont.Small, getText("UI_btn_sort_apply"));
    self.sortAndApplyButton = ISButton:new(self.acceptButton.x - btnWidth - UI_BORDER_SPACING, self.backButton.y,
        btnWidth, BUTTON_HGT, getText("UI_btn_sort_apply"), self, self.onSortAndApply);
    self.sortAndApplyButton:initialise();
    self.sortAndApplyButton:instantiate();
    self.sortAndApplyButton:setAnchorLeft(false);
    self.sortAndApplyButton:setAnchorRight(true);
    self.sortAndApplyButton:setAnchorTop(false);
    self.sortAndApplyButton:setAnchorBottom(true);
    self.sortAndApplyButton:enableBlueColor();
    self.sortAndApplyButton:setFont(UIFont.Small);
    self.sortAndApplyButton:ignoreWidthChange();
    self.sortAndApplyButton:ignoreHeightChange();
    self:addChild(self.sortAndApplyButton);

    btnWidth = BUTTON_PADDING + getTextManager():MeasureStringX(UIFont.Small, getText("UI_mods_ModsOrder"));
    self.modOrderbtn = ISButton:new(self.sortAndApplyButton.x - btnWidth - UI_BORDER_SPACING, self.backButton.y, btnWidth,
        BUTTON_HGT, getText("UI_mods_ModsOrder"), self, ModSelector.onOptionMouseDown);
    self.modOrderbtn.internal = "MODSORDER";
    self.modOrderbtn:initialise();
    self.modOrderbtn:instantiate();
    self.modOrderbtn:setAnchorLeft(false);
    self.modOrderbtn:setAnchorRight(true);
    self.modOrderbtn:setAnchorTop(false);
    self.modOrderbtn:setAnchorBottom(true);
    self.modOrderbtn.borderColor = { r = 1, g = 1, b = 1, a = 0.1 };
    self.modOrderbtn:setFont(UIFont.Small);
    self.modOrderbtn:ignoreWidthChange();
    self.modOrderbtn:ignoreHeightChange();
    self:addChild(self.modOrderbtn);

    btnWidth = BUTTON_PADDING + getTextManager():MeasureStringX(UIFont.Small, getText("UI_mods_MapsOrder"));
    self.mapOrderbtn = ISButton:new(self.modOrderbtn.x - btnWidth - UI_BORDER_SPACING, self.backButton.y, btnWidth,
        BUTTON_HGT, getText("UI_mods_MapsOrder"), self, ModSelector.onOptionMouseDown);
    self.mapOrderbtn.internal = "MAPSORDER";
    self.mapOrderbtn.textColor = { r = 1.0, g = 0.4, b = 0.05, a = 1.0 };
    self.mapOrderbtn:initialise();
    self.mapOrderbtn:instantiate();
    self.mapOrderbtn:setAnchorLeft(false);
    self.mapOrderbtn:setAnchorRight(true);
    self.mapOrderbtn:setAnchorTop(false);
    self.mapOrderbtn:setAnchorBottom(true);
    self.mapOrderbtn.borderColor = { r = 1, g = 1, b = 1, a = 0.1 };
    self.mapOrderbtn:setFont(UIFont.Small);
    self.mapOrderbtn:ignoreWidthChange();
    self.mapOrderbtn:ignoreHeightChange();
    self:addChild(self.mapOrderbtn);

    btnWidth = BUTTON_PADDING + getTextManager():MeasureStringX(UIFont.Small, getText("UI_ResetLua"));
    self.reloadLuaButton = ISButton:new(self.width - btnWidth - UI_BORDER_SPACING - 1, UI_BORDER_SPACING + 1, btnWidth,
        BUTTON_HGT, getText("UI_ResetLua"), self, function()
            RestartChecker:ResetLua("default", "Force");
        end);
    self.reloadLuaButton:initialise();
    self.reloadLuaButton:instantiate();
    self.reloadLuaButton:setAnchorLeft(false);
    self.reloadLuaButton:setAnchorRight(true);
    self.reloadLuaButton:setAnchorTop(true);
    self.reloadLuaButton:setAnchorBottom(false);
    self.reloadLuaButton.borderColor = { r = 0.2, g = 0.8, b = 1, a = 1 };
    self.reloadLuaButton.textColor = { r = 0.2, g = 0.8, b = 1, a = 1 };
    self.reloadLuaButton:setFont(UIFont.Small);
    self.reloadLuaButton:ignoreWidthChange();
    self.reloadLuaButton:ignoreHeightChange();
    self:addChild(self.reloadLuaButton);

    btnWidth = BUTTON_PADDING + getTextManager():MeasureStringX(UIFont.Small, getText("UI_btn_help"));
    self.helpButton = ISButton:new(self.reloadLuaButton.x - btnWidth - UI_BORDER_SPACING, self.reloadLuaButton.y,
        btnWidth, BUTTON_HGT, getText("UI_btn_help"), self, ModSelector.onOptionMouseDown);
    self.helpButton.internal = "HELP";
    self.helpButton:initialise();
    self.helpButton:instantiate();
    self.helpButton:setAnchorLeft(false);
    self.helpButton:setAnchorRight(true);
    self.helpButton:setAnchorTop(true);
    self.helpButton:setAnchorBottom(false);
    self.helpButton.borderColor = { r = 1, g = 1, b = 1, a = 0.1 };
    self.helpButton:setFont(UIFont.Small);
    self.helpButton:ignoreWidthChange();
    self.helpButton:ignoreHeightChange();
    self:addChild(self.helpButton);
end

function ModSelector:prerender()
    self:drawRect(0, 0, self.width, self.height, self.backgroundColor.a, self.backgroundColor.r, self.backgroundColor.g,
        self.backgroundColor.b);
    ISPanelJoypad.prerender(self);
    self:drawTextCentre(getText("UI_mods_SelectMods"), self.width / 2, 10, 1, 1, 1, 1, UIFont.Large);

    local counts = self.model and self.model.modCounts;
    local total = counts and counts.total or 0;
    local active = counts and counts.active or 0;
    local enabled = counts and counts.enabled or 0;
    local disabled = counts and counts.disabled or 0;

    local txtX, txtY, font = UI_BORDER_SPACING + 1, 15, UIFont.Medium;

    local str1 = getText("UI_LoadGameScreen_Mods") .. " " .. active;
    self:drawText(str1, txtX, txtY, 1, 1, 1, 1, font);
    txtX = txtX + getTextManager():MeasureStringX(font, str1 .. " ");

    if enabled ~= 0 or disabled ~= 0 then
        local prefix = " (";
        local sep = " / ";
        local suffix = ") ";

        self:drawText(prefix, txtX, txtY, 1, 1, 1, 1, font);
        txtX = txtX + getTextManager():MeasureStringX(font, prefix);

        local plusPart = "+ " .. enabled .. " ";
        self:drawText(plusPart, txtX, txtY, 0.2, 0.8, 0.2, 1, font);
        txtX = txtX + getTextManager():MeasureStringX(font, plusPart);

        self:drawText(sep, txtX, txtY, 1, 1, 1, 1, font);
        txtX = txtX + getTextManager():MeasureStringX(font, sep);

        local minusPart = "- " .. disabled .. " ";
        self:drawText(minusPart, txtX, txtY, 1.0, 0.2, 0.2, 1, font);
        txtX = txtX + getTextManager():MeasureStringX(font, minusPart);

        self:drawText(suffix, txtX, txtY, 1, 1, 1, 1, font);
        txtX = txtX + getTextManager():MeasureStringX(font, suffix);
    end

    local str3 = " " .. getText("UI_modselector_separator") .. " " .. total;
    self:drawText(str3, txtX, txtY, 1, 1, 1, 1, font);
end

function ModSelector:render()
    ISPanelJoypad.render(self);
    if self:hasBlockingModal() then
        self:drawRect(0, 0, self.width, self.height, 0.5, 0, 0, 0);
    end
end

function ModSelector:selectModByInfo(modInfo)
    if not modInfo then return end

    local modList = self.modListPanel.modList;
    local modIdToSelect = modInfo:getId();
    for i, item in ipairs(modList.items) do
        if item.item.modId == modIdToSelect then
            modList.selected = i;
            modList:ensureVisible(i);
            break;
        end
    end

    self.modInfoPanel:updateView(modInfo);
end

function ModSelector:getMissingOverlay()
    local collection = self.model.currentCollection;
    if not collection then
        return nil
    end

    local selected = self.modListPanel.modList:getSelectedModData();
    local workshopId = selected and collection:getModWorkshopID(selected.modId);
    if workshopId then
        local template = getText("UI_modselector_openWorkshopPage");
        local prefix, suffix = string.match(template, "^(.-){link}(.*)$");

        return {
            prefix = prefix or template,
            linkText = getText("UI_modselector_workshopPageLink"),
            suffix = suffix or "",
            onClick = function()
                activateSteamOverlayToWorkshopItem(workshopId);
            end,
        }
    end

    if not collection:hasWorkshopPage() then
        return { text = getText("UI_modselector_modNotInstalled") };
    end

    local template = getText("UI_modselector_missingCollectionMod");
    local prefix, suffix = string.match(template, "^(.-){link}(.*)$");

    return {
        prefix = prefix or template,
        linkText = getText("UI_modselector_missingCollectionLink"),
        suffix = suffix or "",
        onClick = function()
            activateSteamOverlayToWorkshopItem(collection.workshopID);
        end,
    }
end

function ModSelector:updateView()
    self.modListPanel:updateView();
    self.presetPanel:updateView();

    local showMapOrder = self.model:checkMapConflicts();
    self.mapOrderbtn.enable = showMapOrder;
    self.mapOrderbtn:setVisible(showMapOrder);

    local extrasTooltip = Collections.getExtrasTooltip(self.model.currentCollection, self.model:getActiveMods(), self.model.collectionMods);
    local hasExtras = extrasTooltip ~= nil;

    local isSortLocked = self.model:isSortLocked(self.model.currentCollection);
    self.modOrderbtn:setEnable(not isSortLocked and not hasExtras);
    self.modOrderbtn:setTooltip(extrasTooltip or (isSortLocked and getText("UI_modselector_sortLocked_tooltip") or nil));

    local needsCollectionSort = isSortLocked and self.model:hasCollectionOrderMismatch(self.model.currentCollection);
    self.acceptButton:setEnable(not needsCollectionSort and not hasExtras);
    self.acceptButton:setTooltip(extrasTooltip or (needsCollectionSort and getText("UI_modselector_restoreCollectionOrder_tooltip", getText("UI_btn_sort_apply")) or nil));

    self.sortAndApplyButton:setEnable(not hasExtras);
    self.sortAndApplyButton:setTooltip(extrasTooltip or nil);

    local selectedItem = self.modListPanel.modList:getSelectedModData();
    if self.modInfoPanel and self.modInfoPanel:getIsVisible() then
        if selectedItem then
            self.modInfoPanel:updateView(selectedItem.modInfo);
        end
    end
end

function ModSelector:refreshListView()
    self.modListPanel:refreshList();

    local selectedItem = self.modListPanel.modList:getSelectedModData();
    if selectedItem and selectedItem.modInfo and self.modInfoPanel and self.modInfoPanel:getIsVisible() then
        self.modInfoPanel.titlePanel:setModInfo(selectedItem.modInfo);
    end
end

function ModSelector:onSortAndApply()
    local collection = self.model.currentCollection;

    local sortedModIDs;
    if self.model:isSortLocked(collection) then
        local resolved = ModOrderRules.resolve(collection, { activeMods = self.model:getActiveMods(), onlyActive = true });

        sortedModIDs = {};
        local appliedSet = {};
        for _, modId in ipairs(resolved.list) do
            table.insert(sortedModIDs, modId);
            appliedSet[modId] = true;
        end
        for modId, modData in pairs(self.model.mods) do
            if modData.isActive and not appliedSet[modId] and resolved.classification[modId] == nil then
                table.insert(sortedModIDs, modId);
            end
        end
    end

    if not sortedModIDs then
        local activeModItems = {};
        for modId, modData in pairs(self.model.mods) do
            if modData.isActive then
                table.insert(activeModItems, { item = modData });
            end
        end

        sortedModIDs = MLOS_sorting:SortModsOrder(activeModItems);
    end

    local modArray = self.model:getActiveMods():getMods();
    modArray:clear();
    for _, modId in ipairs(sortedModIDs) do
        modArray:add(modId);
    end

    self:onAccept();
end

function ModSelector:onBackMouseDown()
    self.model:restoreInitialMods();

    self.model.currentCollection = nil;

    local presetPanel = self.presetPanel;
    if presetPanel and presetPanel.presetCombo then
        presetPanel.presetCombo.selected = 1;
    end

    self.model:refreshMods();
    self.model:discardChanges();

    self:setVisible(false);
    if self.joyfocus then
        self:clearJoypadFocus();
        self.joyfocus.focus = self.returnToUI;
        updateJoypadFocus(self.joyfocus);
    end
end

Functions.PreHook.Add(ModSelector, "onAccept", function(self)
    if self.model.isServerSettingsMods or self.model.loadGameFolder then
        return
    end
    self.model:setCollection(self.model.currentCollection);
end);

function ModSelector:update()
    ISPanelJoypad.update(self);

    if not self.modListPanel.modList.items or #self.modListPanel.modList.items == 0 then return end
    if self.modListPanel.searchEntry:isFocused() then return end

    local up = isKeyDown(Keyboard.KEY_UP);
    local down = isKeyDown(Keyboard.KEY_DOWN);

    if up or down then
        local now = getTimestampMs();
        local move = false;
        local direction = up and "up" or "down";

        if self.lastKey ~= direction then
            self.lastKey = direction;
            self.repeatTimer = now + 500;
            move = true;
        elseif now > self.repeatTimer then
            self.repeatTimer = now + 50;
            move = true;
        end

        if move then
            local modList = self.modListPanel.modList;
            local step = isKeyDown(Keyboard.KEY_LSHIFT) and 5 or 1;
            if up then
                modList.selected = math.max(1, modList.selected - step);
            else
                modList.selected = math.min(#modList.items, modList.selected + step);
            end

            local selectedItem = modList.items[modList.selected] and modList.items[modList.selected].item;
            if selectedItem then
                self.modInfoPanel:updateView(selectedItem.modInfo);
            end

            modList:ensureVisible(modList.selected);
        end
    else
        self.lastKey = nil;
    end
end

function ModSelector:hasBlockingModal()
    if self.exportWindow and self.exportWindow:isReallyVisible() then
        return true
    end
    if self.disableConfirmWindow and self.disableConfirmWindow:isReallyVisible() then
        return true
    end
    if self.categorySelectWindow and self.categorySelectWindow:isReallyVisible() then
        return true
    end
    if self.missingModsWindow and self.missingModsWindow:isReallyVisible() then
        return true
    end
    return false
end

function ModSelector:closeBlockingModal()
    if self.categorySelectWindow and self.categorySelectWindow:isReallyVisible() then
        self.categorySelectWindow:onClose();
        return true
    end
    if self.disableConfirmWindow and self.disableConfirmWindow:isReallyVisible() then
        self.disableConfirmWindow:onClose();
        return true
    end
    if self.exportWindow and self.exportWindow:isReallyVisible() then
        self.exportWindow:onClose();
        return true
    end
    if self.missingModsWindow and self.missingModsWindow:isReallyVisible() then
        self.missingModsWindow:onClose();
        return true
    end
    return false
end

function ModSelector:onKeyRelease(key)
    if key == Keyboard.KEY_ESCAPE and self:closeBlockingModal() then
        return
    end
    if key == Keyboard.KEY_RETURN and self:hasBlockingModal() then
        return
    end

    if self.modListPanel.searchEntry:isFocused() then
        if key == Keyboard.KEY_ESCAPE then
            self.backButton:forceClick();
        end
        return
    end

    if key == Keyboard.KEY_ESCAPE then
        self.backButton:forceClick();
        return
    end

    if key == Keyboard.KEY_RETURN then
        self.acceptButton:forceClick();
        return
    end

    local modList = self.modListPanel.modList;
    if not modList or not modList.items or #modList.items == 0 or modList.selected == -1 then
        return
    end

    if key == Keyboard.KEY_SPACE then
        local selectedMod = modList.items[modList.selected].item;
        self.model:forceActivateMods(selectedMod.modInfo, not selectedMod.isActive);
    end
end