require "OptionScreens/MainScreen"
require "ModManager/ModOptions/ModOptionsScreen"
require "ModManager/OptionScreens/ModSelector/ModSelectorModel"

local ModListData = require("ModManager/Util/ModListData");
local ModOrderRules = require("ModManager/Util/ModOrderRules");
local CollectionState = require("ModManager/System/CollectionState");
local RestartChecker = require("ModManager/System/RestartChecker");

local PULSE_PERIOD_MS = CollectionState.PULSE_PERIOD_MS;
local PULSE_ALPHA_MIN = CollectionState.PULSE_ALPHA_MIN;
local PULSE_ALPHA_SPAN = CollectionState.PULSE_ALPHA_SPAN;

local function applyCollectionWithSorting(collection)
    local defaultMods = ActiveMods.getById("default");
    local resolved = ModOrderRules.resolve(collection, { activeMods = defaultMods });
    local sortedModIDs = ModSelector.Model:getCollectionFinalOrder(collection, resolved.list);

    local modArray = defaultMods:getMods();
    modArray:clear();
    for _, modId in ipairs(sortedModIDs) do
        modArray:add(modId);
    end

    ActiveMods.getById("currentGame"):copyFrom(defaultMods);

    saveModsFile();
    RestartChecker:ResetLua("default", "modsChanged");
end

Functions.PostHook.Add(MainScreen, "instantiate", function(self)
    if not self.inGame and self.modsOption then
        local collectionState = nil;
        local pulseColor = nil;
        local tooltipDescription = nil;
        local tooltip = nil;

        local function refreshCollectionState()
            local currentName = ModListData.data.collection;
            local collection = currentName and MAPI.Collections:get(currentName);
            local states = CollectionState.getStates(collection, ActiveMods.getById("default"));
            collectionState = states[1];
            pulseColor = collectionState and collectionState.color;
            tooltipDescription = CollectionState.getTooltip(states, true);

            if tooltip then
                tooltip.description = tooltipDescription or "";
                if not pulseColor and tooltip:getIsVisible() then
                    tooltip:setVisible(false);
                    tooltip:removeFromUIManager();
                end
            end
        end

        refreshCollectionState();

        if self.bottomPanel then
            Functions.PostHook.Add(self.bottomPanel, "setVisible", function(panel, visible)
                if visible then
                    refreshCollectionState();
                end
            end);
        end

        self.modsOption.onMouseDown = function(item, x, y)
            if tooltip and tooltip:getIsVisible() then
                tooltip:setVisible(false);
                tooltip:removeFromUIManager();
            end
            if collectionState and isKeyDown(Keyboard.KEY_LSHIFT) then
                if collectionState.missingMods then
                    activateSteamOverlayToWorkshopItem(collectionState.collection.workshopID);
                else
                    applyCollectionWithSorting(collectionState.collection);
                end
                return
            end
            MainScreen.onMenuItemMouseDownMainMenu(item, x, y);
        end

        self.modsOption.prerender = function(label)
            label.fade:update();
            local t = label.fade:fraction();

            local padLeft = 6;
            local padRight = 6;
            local w = label:getWidth() + padLeft + padRight;
            local h = label:getHeight();

            if pulseColor then
                local time = getTimestampMs();
                local wave = (math.sin(time / PULSE_PERIOD_MS) + 1) / 2;
                local pulseAlpha = PULSE_ALPHA_MIN + PULSE_ALPHA_SPAN * wave;

                local a = pulseAlpha * (1 - t) + 0.5 * t;
                label:drawRect(0 - padLeft, 0, w, h, a, pulseColor.r, pulseColor.g, pulseColor.b);
            elseif t > 0 then
                label:drawRect(0 - padLeft, 0, w, h, 0.5 * t, 0.3, 0.3, 0.3);
            end

            local shouldShowTooltip = pulseColor and (label:isMouseOver() or label.joypadFocused);
            if shouldShowTooltip then
                if not tooltip then
                    tooltip = ISToolTip:new();
                    tooltip:initialise();
                    tooltip:setOwner(label);
                    tooltip:setVisible(false);
                    tooltip:setAlwaysOnTop(true);
                    tooltip.followMouse = true;
                    tooltip.description = tooltipDescription;
                end
                if not tooltip:getIsVisible() then
                    tooltip:addToUIManager();
                    tooltip:setVisible(true);
                end
            elseif tooltip and tooltip:getIsVisible() then
                tooltip:setVisible(false);
                tooltip:removeFromUIManager();
            end

            ISLabel.prerender(label);
        end
    end

    if self.inGame and self.optionsOption and #PZAPI.ModOptions.Data > 0 then
        local labelHgt = self.optionsOption:getHeight();
        local labelX = self.optionsOption:getX();
        local labelSeparator = 16;

        self.modOptionsOption = ISLabel:new(labelX, 0, labelHgt, getText("UI_mainscreen_btn_configs"), 1, 1, 1, 1, UIFont.Large, true);
        self.modOptionsOption.internal = "MODOPTIONS";
        self.modOptionsOption:initialise();
        self.modOptionsOption.onMouseDown = MainScreen.onMenuItemMouseDownMainMenu;

        self.modOptionsOption.fade = UITransition.new();
        self.modOptionsOption.fade:setFadeIn(false);
        self.modOptionsOption.prerender = MainScreen.prerenderBottomPanelLabel;

        self.bottomPanel:addChild(self.modOptionsOption);

        local yDelta = self.modOptionsOption:getHeight() + labelSeparator;

        if self.sb_options then
            self.modOptionsOption:setY(self.optionsOption:getBottom() + labelSeparator);
            self.sb_options:setY(self.sb_options:getY() + yDelta);
            if self.exitOption then
                self.exitOption:setY(self.exitOption:getY() + yDelta);
            end
            if self.quitToDesktopOption then
                self.quitToDesktopOption:setY(self.quitToDesktopOption:getY() + yDelta);
            end
        else
            local newY = self.optionsOption:getBottom() + labelSeparator;
            self.modOptionsOption:setY(newY);
            if self.exitOption then
                self.exitOption:setY(self.exitOption:getY() + yDelta);
            end
            if self.quitToDesktopOption then
                self.quitToDesktopOption:setY(self.quitToDesktopOption:getY() + yDelta);
            end
        end

        self.maxMenuItemWidth = math.max(self.maxMenuItemWidth, self.modOptionsOption:getWidth());
        for _, child in pairs(self.bottomPanel:getChildren()) do
            if child.Type == "ISLabel" then
                child:setWidth(self.maxMenuItemWidth);
            end
        end
        self.bottomPanel:setWidth(self.maxMenuItemWidth);
        self.bottomPanel:setHeight(self.bottomPanel:getHeight() + yDelta);

        if self.sb_options and self.sb_options.prerender ~= MainScreen.prerenderBottomPanelLabel then
            self.sb_options.fade = UITransition.new();
            self.sb_options.fade:setFadeIn(false);
            self.sb_options.prerender = MainScreen.prerenderBottomPanelLabel;
            self.sb_options.setJoypadFocused = NewGameScreen.Label_setJoypadFocused;
        end
    end
end);

Functions.PostHook.Add(MainScreen, "render", function(self)
    if self.inGame and isClient() and self.modOptionsOption and self.modOptionsOption:isVisible() then
        local labelSeparator = 16;

        local newY = self.optionsOption:getBottom();
        self.modOptionsOption:setY(newY);

        newY = self.modOptionsOption:getBottom() + labelSeparator;

        if self.sb_options and self.sb_options:isVisible() then
            self.sb_options:setY(newY);
            newY = self.sb_options:getBottom() + labelSeparator;
        end

        if self.exitOption then
            self.exitOption:setY(newY);
            newY = self.exitOption:getBottom();
        end

        if self.quitToDesktopOption then
            self.quitToDesktopOption:setY(newY);
            newY = self.quitToDesktopOption:getBottom();
        end

        self.bottomPanel:setHeight(newY);
    end
end);

Functions.PostHook.Add(MainScreen, "onGainJoypadFocus", function(self)
    if self.inGame and self.modOptionsOption then
        for i, buttons in ipairs(self.joypadButtonsY) do
            if buttons[1] == self.optionsOption then
                table.insert(self.joypadButtonsY, i + 1, { self.modOptionsOption });
                break;
            end
        end
    end
end);

Events.OnKeyPressed.Remove(ToggleEscapeMenu);
local original_ToggleEscapeMenu = ToggleEscapeMenu;
ToggleEscapeMenu = function(key)
    if MainScreen.instance and MainScreen.instance.inGame and ModOptionsScreen.instance and ModOptionsScreen.instance:isReallyVisible() then
        if getCore():isKey("Main Menu", key) or (getCore():getKey("Main Menu") == 0 and key == Keyboard.KEY_ESCAPE) then
            if ModOptionsScreen.instance.duplicateKeybindDialog then
                ModOptionsScreen.instance:onKeyRelease(Keyboard.KEY_ESCAPE);
                return
            end
        end
    end
    original_ToggleEscapeMenu(key);
end
Events.OnKeyPressed.Add(ToggleEscapeMenu);

local original_onMenuItemMouseDownMainMenu = MainScreen.onMenuItemMouseDownMainMenu;
function MainScreen.onMenuItemMouseDownMainMenu(item, x, y)
    if item.internal == "MODOPTIONS" then
        getSoundManager():playUISound("UIActivateMainMenuItem");
        local joypadData = JoypadState.getMainMenuJoypad();

        MainScreen.instance.bottomPanel:setVisible(false);

        local screenW, screenH = getCore():getScreenWidth(), getCore():getScreenHeight();
        local width = screenW * 0.7;
        local height = screenH * 0.8;
        local x = (screenW - width) / 2;
        local y = (screenH - height) / 2;
        local modOptions = ModOptionsScreen:new(x, y, width, height);
        modOptions:initialise();
        modOptions:instantiate();
        MainScreen.instance:addChild(modOptions);
        modOptions:bringToTop();
        modOptions:setCapture(true);

        modOptions.returnToUI = MainScreen.instance;
        modOptions:setVisible(true, joypadData);
        return
    end
    original_onMenuItemMouseDownMainMenu(item, x, y);
end