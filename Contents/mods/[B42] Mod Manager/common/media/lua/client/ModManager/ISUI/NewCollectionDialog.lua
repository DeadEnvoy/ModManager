require "ISUI/ISModalDialog"
require "ModManager/ISUI/ResetOverlay"

local ModListData = require("ModManager/Util/ModListData");
local ModOrderRules = require("ModManager/Util/ModOrderRules");
local Collections = require("ModManager/System/Collections");

local FONT_HGT_SMALL = getTextManager():getFontHeight(UIFont.Small);
local UI_BORDER_SPACING = 10;

NewCollectionDialog = ISModalDialog:derive("NewCollectionDialog");

local function splitLines(str)
    local lines = {};
    local start = 1;
    while true do
        local pos = string.find(str, "\n", start, true);
        if not pos then
            table.insert(lines, string.sub(str, start));
            break;
        end
        table.insert(lines, string.sub(str, start, pos - 1));
        start = pos + 1;
    end
    return lines
end

local PLURAL_RULES = {
    FR = "french",
    PL = "slavic",
    RU = "slavic",
};

local function getPluralForm(count)
    local rule = PLURAL_RULES[getCore():getOptionLanguageName()];
    if rule == "slavic" then
        local mod10, mod100 = count % 10, count % 100;
        if mod10 == 1 and mod100 ~= 11 then
            return "one"
        end
        if mod10 >= 2 and mod10 <= 4 and (mod100 < 12 or mod100 > 14) then
            return "few"
        end
        return "many"
    end
    if (rule == "french" and count <= 1) or count == 1 then
        return "one"
    end
    return "many"
end

local function getUnseenCollections()
    local unseen = {};
    for _, collection in ipairs(Collections.getAll()) do
        local collections = ModListData.collectionsData[collection.ownerModID];
        local entry = collections and collections[collection.id];
        if not entry or not entry.seen then
            table.insert(unseen, collection);
        end
    end
    return unseen
end

local function markCollectionsSeen(collectionList)
    local changed = false;
    for _, collection in ipairs(collectionList) do
        local collections = ModListData.collectionsData[collection.ownerModID];
        if not collections then
            collections = {};
            ModListData.collectionsData[collection.ownerModID] = collections;
        end
        local entry = collections[collection.id];
        if not entry or not entry.seen then
            collections[collection.id] = { seen = true };
            changed = true;
        end
    end
    if changed then
        ModListData:save("collections");
    end
end

local function pruneUnregisteredCollections()
    local registeredKeys = {};
    for _, collection in ipairs(Collections.getAll()) do
        registeredKeys[collection.key] = true;
    end

    local changed = false;
    for ownerModID, collections in pairs(ModListData.collectionsData) do
        if not getModInfoByID(ownerModID) then
            ModListData.collectionsData[ownerModID] = nil;
            changed = true;
        elseif ActiveMods.getById("default"):isModActive(ownerModID) then
            for collectionId in pairs(collections) do
                if not registeredKeys[ownerModID .. "/" .. collectionId] then
                    collections[collectionId] = nil;
                    changed = true;
                end
            end
            local empty = true;
            for _ in pairs(collections) do
                empty = false;
            end
            if empty then
                ModListData.collectionsData[ownerModID] = nil;
            end
        end
    end

    if changed then
        ModListData:save("collections");
    end
end

local function getDialogHeight(lineCount, buttonHeight)
    return 20 + lineCount * FONT_HGT_SMALL + 20 + buttonHeight + 10
end

local function getDialogLines(collection)
    local text = getText(
        "UI_mainscreen_collectionDetected_dialog",
        collection.name,
        getText("UI_mainscreen_collectionModsCount_" .. getPluralForm(#collection.mods), #collection.mods),
        #ModOrderRules.resolve(collection, { activeMods = ActiveMods.getById("default") }).kept,
        getText("UI_modselector_separator"),
        #collection.mods
    );
    return splitLines(text)
end

local function openNewCollectionDialog(collection)
    local lines = getDialogLines(collection);

    local w, h = 350, 150;
    local dialog = NewCollectionDialog:new((getCore():getScreenWidth() / 2) - w / 2, (getCore():getScreenHeight() / 2) - h / 2, w, h, lines, collection);
    dialog.minWidth = dialog.width;
    dialog.widthFraction = dialog.width / getCore():getScreenWidth();
    dialog:initialise();
    dialog:setAlwaysOnTop(true);
    dialog:addToUIManager();

    local joypadData = JoypadState.getMainMenuJoypad();
    if joypadData then
        dialog.param1 = joypadData.focus;
        joypadData.focus = dialog;
        updateJoypadFocus(joypadData);
    end
end

local function showApplyOverlay()
    UIManager.clearArrays();
    if MainScreen.instance then
        MainScreen.instance:setVisible(false);
    end

    local overlay = ResetOverlay:new("UI_mainscreen_collectionApply_overlay");
    overlay:initialise();
    overlay:addToUIManager();
end

local pendingApply = nil;
local overlayShown = false;

local function onFETickApply()
    if not overlayShown then
        showApplyOverlay();
        overlayShown = true;
        return
    end
    Events.OnFETick.Remove(onFETickApply);
    overlayShown = false;
    Collections.applyCollection(pendingApply);
end

local function onResolutionChange(oldw, oldh, neww, newh)
    local dialog = NewCollectionDialog.instance;
    if not dialog then
        return
    end

    local width = math.max(dialog.minWidth, math.floor(neww * dialog.widthFraction));
    dialog:setWidth(width);
    dialog:setX((neww - width) / 2);
    dialog:setY((newh - dialog.height) / 2);

    local btnWid = dialog.yes:getWidth();
    dialog.yes:setX((width - UI_BORDER_SPACING) / 2 - btnWid);
    dialog.no:setX((width + UI_BORDER_SPACING) / 2);
end

function NewCollectionDialog:initialise()
    ISModalDialog.initialise(self);
    self:setHeight(getDialogHeight(#self.lines, self.yes:getHeight()));
    self:setX(getCore():getScreenWidth() / 2 - self.width / 2);
    self:setY(getCore():getScreenHeight() / 2 - self.height / 2);
    self.yes.onclick = NewCollectionDialog.onClick;
    self.no.onclick = NewCollectionDialog.onClick;
end

function NewCollectionDialog:onClick(button)
    if button.internal == "NO" then
        local unseen = getUnseenCollections();
        if #unseen > 1 then
            markCollectionsSeen({ self.param2 });
            self:showCollection(unseen[1] == self.param2 and unseen[2] or unseen[1]);
            return
        end
    end
    ISModalDialog.onClick(self, button);
end

function NewCollectionDialog:onModalClick(button, prevFocus, collection)
    NewCollectionDialog.instance = nil;

    local joypadData = JoypadState.getMainMenuJoypad();
    if joypadData and prevFocus then
        joypadData.focus = prevFocus;
        updateJoypadFocus(joypadData);
    end

    if button.internal == "YES" then
        markCollectionsSeen(getUnseenCollections());
        ModListData:setCollection(collection.key);
        pendingApply = collection;
        Events.OnFETick.Add(onFETickApply);
        return
    end

    markCollectionsSeen({ collection });
end

function NewCollectionDialog:showCollection(collection)
    self.lines = getDialogLines(collection);
    self.param2 = collection;
    self:setHeight(getDialogHeight(#self.lines, self.yes:getHeight()));
    self:setY(getCore():getScreenHeight() / 2 - self.height / 2);
end

function NewCollectionDialog:hide()
    local dialog = NewCollectionDialog.instance;
    if dialog and dialog:getIsVisible() then
        dialog:setVisible(false);
        dialog:removeFromUIManager();
    end
end

function NewCollectionDialog:show()
    local dialog = NewCollectionDialog.instance;
    if dialog and not dialog:getIsVisible() then
        dialog:addToUIManager();
        dialog:setVisible(true);
    end
end

function NewCollectionDialog:prerender()
    self:drawRect(0, 0, self.width, self.height, self.backgroundColor.a, self.backgroundColor.r, self.backgroundColor.g, self.backgroundColor.b);
    self:drawRectBorder(0, 0, self.width, self.height, self.borderColor.a, self.borderColor.r, self.borderColor.g, self.borderColor.b);

    local y = 20;
    for i = 1, #self.lines do
        self:drawTextCentre(self.lines[i], self:getWidth() / 2, y, 1, 1, 1, 1, UIFont.Small);
        y = y + FONT_HGT_SMALL;
    end
end

function NewCollectionDialog:new(x, y, width, height, lines, collection)
    local o = ISModalDialog.new(self, x, y, width, height, table.concat(lines, "\n"), true, NewCollectionDialog, NewCollectionDialog.onModalClick, nil, nil, collection);
    o.lines = lines;
    NewCollectionDialog.instance = o;
    return o
end

local function onMainMenuEnter()
    pruneUnregisteredCollections();

    local unseen = getUnseenCollections();
    if #unseen == 0 then
        return
    end

    if Collections.getActiveCollection() then
        markCollectionsSeen(unseen);
        return
    end

    if not NewCollectionDialog.instance then
        openNewCollectionDialog(unseen[1]);
        return
    end

    NewCollectionDialog:show();
end

Events.OnMainMenuEnter.Add(onMainMenuEnter);
Events.OnResolutionChange.Add(onResolutionChange);