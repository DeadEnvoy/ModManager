require "ISUI/ISScrollingListBox"
require "OptionScreens/ModSelector/ModListBox"

local ModListBox = ModSelector.ModListBox;
local ErrorTracker = require("ModManager/System/ErrorTracker");

local FONT_HGT_SMALL = getTextManager():getFontHeight(UIFont.Small);
local FONT_HGT_LARGE = getTextManager():getFontHeight(UIFont.Large);
local BUTTON_HGT = FONT_HGT_SMALL + 6;
local UI_BORDER_SPACING = 10;
local TEXT_SPACING = getTextManager():MeasureStringX(UIFont.Small, "  ");
local GHC = getCore():getGoodHighlitedColor();
local BHC = getCore():getBadHighlitedColor();
local LOCK_ICON = getTexture("media/ui/ModManager/Icons/" .. FONT_HGT_LARGE .. "/Lock.png");
local WARNING_ICON = getTexture("media/ui/ModManager/Icons/" .. FONT_HGT_SMALL .. "/Warning.png");
local FALLBACK_ICON = getTexture("Item_Pie.png");

ModListBox.ITEM_HEIGHT = UI_BORDER_SPACING*2 + BUTTON_HGT + 2;

local errorDateSdf, errorDateClockFormat;
local function formatErrorDate(timestampMs)
    local clockFormat = getCore():getOptionClockFormat();
    if errorDateClockFormat ~= clockFormat then
        errorDateClockFormat = clockFormat;
        errorDateSdf = SimpleDateFormat.new(clockFormat == 2 and "dd.MM.yy" or "MM/dd/yy");
    end
    return errorDateSdf:format(timestampMs)
end

local function isMouseOverWarningIcon(self, rect)
    if not rect then
        return false
    end

    local mx, my = self:getMouseX(), self:getMouseY();
    return mx >= rect.x and mx < rect.x + rect.w and my >= rect.y and my < rect.y + rect.h;
end

function ModListBox:doDrawItem(y, item, alt)
    local height = self.ITEM_HEIGHT;

    local yOnScreen = y + self:getYScroll();
    if (yOnScreen + height < 0) or (yOnScreen >= self.height) then
        return y + height
    end

    local width = self.width;
    local isMouseOver = self.mouseoverselected == item.index;

    if self.selected == item.index then
        self:drawRect(0, y, width, height, 0.3, 0.7, 0.35, 0.15);

        if self.parent.joyfocus ~= nil and self.parent.joypadListFocus then
            self:drawTextureScaled(self.joypadStarButtonTex, self:getWidth() - 48 - 40, 8 + y, 24, 24, 1, 1, 1, 1);
        end
    end
    self:drawRectBorder(0, y, width, height, 0.5, self.borderColor.r, self.borderColor.g, self.borderColor.b);
    self:drawRectBorder(height-1, y, 1, height, 0.5, self.borderColor.r, self.borderColor.g, self.borderColor.b);

    local shift = (height - self.boxSize)/2;
    local mouseOverTick = isMouseOver and not item.item.isProtected and not item.item.isMissing
        and (self:getMouseX() > shift) and (self:getMouseX() < self.boxSize + shift)
        and (self:getMouseY() > shift + y) and (self:getMouseY() < shift + y + self.boxSize);
    if mouseOverTick then
        self.mouseOverTickBox = item;
    end

    self.tickFades = self.tickFades or {};
    local tickFade = self.tickFades[item.item.modId];
    if not tickFade then
        tickFade = UITransition.new();
        self.tickFades[item.item.modId] = tickFade;
    end
    tickFade:setFadeIn(mouseOverTick);
    tickFade:update();
    local tickAlpha = self.borderColor.a + (0.5 - self.borderColor.a) * tickFade:fraction();
    self:drawRectBorder(shift, shift + y, self.boxSize, self.boxSize, tickAlpha, self.borderColor.r, self.borderColor.g, self.borderColor.b);

    if item.item.isMissing then
        self:drawTextureScaled(self.cantTexture, shift + 2, shift + 2 + y, self.boxSize-4, self.boxSize-4, 1, BHC:getR(), BHC:getG(), BHC:getB());
    elseif item.item.isProtected then
        self:drawTextureScaled(LOCK_ICON, shift + 2, shift + 2 + y, self.boxSize-4, self.boxSize-4, 1, 0.6, 0.6, 0.6);
    elseif item.item.isActive then
        local tr, tg, tb = GHC:getR(), GHC:getG(), GHC:getB();
        if item.item.isExtra then
            tr, tg, tb = 0.9, 0.45, 0.0;
        elseif item.item.defaultActive == false then
            tr, tg, tb = 0.2, 0.8, 1.0;
        end
        self:drawTextureScaled(self.tickTexture, shift + 2, shift + 2 + y, self.boxSize-4, self.boxSize-4, 1, tr, tg, tb);
    else
        if not item.item.isAvailable then
            self:drawTextureScaled(self.cantTexture, shift + 2, shift + 2 + y, self.boxSize-4, self.boxSize-4, 1, BHC:getR(), BHC:getG(), BHC:getB());
        end
    end

    local iconX = height + UI_BORDER_SPACING;
    local iconY = y + (height - BUTTON_HGT) / 2;
    local iconTexture = item.item.iconTexture or FALLBACK_ICON;
    self:drawTextureScaled(iconTexture, iconX, iconY, BUTTON_HGT, BUTTON_HGT, 1, 1, 1, 1);

    if item.item.supportLinks and #item.item.supportLinks > 0 then
        local supportIconSize = BUTTON_HGT * 0.45;
        local supportIconOffset = BUTTON_HGT * 0.12;
        local supportIconX = iconX + BUTTON_HGT - supportIconSize + supportIconOffset;
        local supportIconY = iconY + BUTTON_HGT - supportIconSize + supportIconOffset;
        self:drawTextureScaled(getTexture("media/ui/ModManager/Icons/Support.png"), supportIconX, supportIconY, supportIconSize, supportIconSize, 1, 1, 1, 1);
    end

    local itemPadY = (height - self.fontHgt) / 2;

    local starOffset = 0;
    if self:isVScrollBarVisible() then
        starOffset = 10;
    end
    local starX = width - UI_BORDER_SPACING - BUTTON_HGT - 1 - starOffset;
    local starY = y + UI_BORDER_SPACING + 1;

    local showStar = (item.item.favorite or isMouseOver) and not item.item.isMissing;

    local author = item.item.author;
    local authorText = "";
    local authorWidth = 0;

    local authorX = starX - 10;
    if not showStar then
        authorX = starX + BUTTON_HGT;
    end

    if author and author ~= "" then
        authorText = author;
        authorWidth = getTextManager():MeasureStringX(self.font, authorText);
    end

    local nameToDraw = item.item.isMissing and item.item.modId or item.item.name;
    local nameX = height * 2;
    item.warningIconRect = nil;

    if item.item.errors ~= nil then
        local warnIconSize = FONT_HGT_SMALL;
        local warnIconY = y + (height - warnIconSize) / 2;
        local warnIconX = nameX;
        self:drawTextureScaledAspect(WARNING_ICON, warnIconX, warnIconY, warnIconSize, warnIconSize, 1);

        item.warningIconRect = {
            x = warnIconX,
            y = warnIconY,
            w = warnIconSize,
            h = warnIconSize,
            errors = item.item.errors,
        };

        nameX = nameX + warnIconSize + 6;
    end

    local nameWidth = getTextManager():MeasureStringX(self.font, nameToDraw);
    local textSpacing = TEXT_SPACING;
    local rightBoundary = starX - textSpacing;
    if authorText ~= "" then
        rightBoundary = authorX - authorWidth - textSpacing;
    end

    local r,g,b = 0.9, 0.9, 0.9;
    if item.item.isMissing then
        r, g, b = BHC:getR(), BHC:getG(), BHC:getB();
    elseif item.item.isAvailable then
        if item.item.isActive then
            r, g, b = GHC:getR(), GHC:getG(), GHC:getB();
            if item.item.isExtra then
                r, g, b = 0.9, 0.45, 0.0;
            elseif item.item.defaultActive == false then
                r, g, b = 0.2, 0.8, 1.0;
            end
        elseif item.item.isIncompatible then
            r, g, b = 0.9, 0.45, 0.0;
        end
        if item.item.isIncompatible then
            if isMouseOverWarningIcon(self, item.warningIconRect) then
                item.tooltip = nil;
            else
                item.tooltip = getText("UI_modselector_incompatibleWith");
                for v, _ in pairs(item.item.incompatibleWith) do
                    item.tooltip = item.tooltip .. "\n" .. v;
                end
            end
        end
    else
        r, g, b = BHC:getR(), BHC:getG(), BHC:getB();
    end

    if item.item.isHidden then
        r,g,b = 0.6, 0.6, 0.6;
    end
    local category = item.item.category;
    local categoryText = "";
    local categoryWidth = 0;
    if category and category ~= "" then
        categoryText = "[" .. getText("UI_modinfopanel_Category_" .. category) .. "]";
        categoryWidth = getTextManager():MeasureStringX(UIFont.Small, categoryText);
    end

    if nameX + nameWidth > rightBoundary then
        local truncBoundary = rightBoundary;
        if categoryText ~= "" then
            truncBoundary = truncBoundary - categoryWidth - textSpacing;
        end
        if item.truncCacheKey ~= nameX .. "|" .. truncBoundary then
            local truncated = item.item.name or nameToDraw;
            while #truncated > 5 and (nameX + getTextManager():MeasureStringX(self.font, truncated .. "...") > truncBoundary) do
                truncated = string.sub(truncated, 1, #truncated - 1);
            end
            item.truncCacheKey = nameX .. "|" .. truncBoundary;
            item.truncCache = truncated .. "...";
        end
        nameToDraw = item.truncCache;
    end

    self:drawText(nameToDraw, nameX, y+itemPadY, r, g, b, 0.9, self.font);

    if categoryText ~= "" then
        local catX = nameX + getTextManager():MeasureStringX(self.font, nameToDraw) + textSpacing;
        local catPadY = (height - FONT_HGT_SMALL) / 2;
        self:drawText(categoryText, catX, y + catPadY, 0.6, 0.6, 0.6, 0.9, UIFont.Small);
    end

    if authorText ~= "" then
        self:drawTextRight(authorText, authorX, y + itemPadY, 0.7, 0.7, 0.7, 0.9, self.font);
    end

    if showStar then
        local mouseOverStar = isMouseOver
            and (self:getMouseX() > starX)
            and (self:getMouseX() < starX + BUTTON_HGT)
            and (self:getMouseY() > starY)
            and (self:getMouseY() < starY + BUTTON_HGT);
        if mouseOverStar then
            self.mouseOverFavoriteButton = item;
        end

        self.starFades = self.starFades or {};
        local starFade = self.starFades[item.item.modId];
        if not starFade then
            starFade = UITransition.new();
            self.starFades[item.item.modId] = starFade;
        end
        starFade:setFadeIn(mouseOverStar);
        starFade:update();
        local starFraction = starFade:fraction();

        if item.item.favorite then
            if starFraction > 0 then
                self:drawTextureScaled(self.starUnsetTexture, starX, starY, BUTTON_HGT, BUTTON_HGT, starFraction, 1, 1, 1);
            end
            self:drawTextureScaled(self.starSetTexture, starX, starY, BUTTON_HGT, BUTTON_HGT, 1 - 0.75 * starFraction, 1, 1, 1);
        else
            self:drawTextureScaled(self.starUnsetTexture, starX, starY, BUTTON_HGT, BUTTON_HGT, 1, 1, 1, 1);
            if starFraction > 0 then
                self:drawTextureScaled(self.starSetTexture, starX, starY, BUTTON_HGT, BUTTON_HGT, 0.25 * starFraction, 1, 1, 1);
            end
        end
    end

    y = y + height;
    return y
end

local function ensureErrorTooltip(self)
    local tooltip = ISToolTip:new();
    tooltip:initialise();
    tooltip:setOwner(self);
    tooltip:setVisible(false);
    tooltip:setAlwaysOnTop(true);
    tooltip.followMouse = true;
    tooltip.font = UIFont.Small;
    tooltip.labelPrefix = getText("UI_modselector_errorsDetected");

    tooltip.layoutContents = function(tt, x, y, myWidth)
        local font = tt.font;
        local textManager = getTextManager();

        local prefixW = textManager:MeasureStringX(font, tt.labelPrefix);
        local totalW = textManager:MeasureStringX(font, tt.totalCountText);
        local maxRowW = prefixW + 20 + totalW;

        local lines = tt.errorLines;
        for _, err in ipairs(lines) do
            local locW = textManager:MeasureStringX(font, err.location .. " (" .. err.countText .. ")");
            local dateW = textManager:MeasureStringX(font, err.dateText);
            local rowW = locW + 20 + dateW;
            if rowW > maxRowW then
                maxRowW = rowW;
            end
        end

        local numLines = 1 + #lines;
        local totalH = numLines * FONT_HGT_SMALL;
        return maxRowW + 10, totalH + 12
    end

    tooltip.renderContents = function(tt)
        local font = tt.font;
        local curY = 6;

        tt:drawText(tt.labelPrefix, 10, curY, 1, 1, 1, 1, font);
        tt:drawTextRight(tt.totalCountText, tt.width - 10, curY, 1, 0.25, 0.25, 1, font);
        curY = curY + FONT_HGT_SMALL;

        local lines = tt.errorLines;
        for _, err in ipairs(lines) do
            tt:drawText(err.location .. " (" .. err.countText .. ")", 10, curY, 0.6, 0.6, 0.6, 1, font);
            tt:drawTextRight(err.dateText, tt.width - 10, curY, 0.6, 0.6, 0.6, 1, font);
            curY = curY + FONT_HGT_SMALL;
        end
    end

    return tooltip
end

Functions.PostHook.Add(ModListBox, "prerender", function(self)
    local selected = self.mouseoverselected or -1;
    local r = nil;
    if selected > 0 and self.items then
        local item = self.items[selected];
        r = item and item.warningIconRect;
    end

    if r and isMouseOverWarningIcon(self, r) then
        if not self.errorToolTip then
            self.errorToolTip = ensureErrorTooltip(self);
        end

        local tt = self.errorToolTip;
        if tt.targetErrors ~= r.errors then
            tt.targetErrors = r.errors;
            local errorLines = {};
            for loc, errData in pairs(r.errors) do
                local cnt = errData.count;
                local countText = "x" .. (cnt >= 1000 and "999+" or tostring(cnt));
                table.insert(errorLines, {
                    location = loc,
                    countText = countText,
                    dateText = formatErrorDate(errData.timestamp or 0),
                    timestamp = errData.timestamp or 0,
                });
            end
            table.sort(errorLines, function(a, b) return a.timestamp < b.timestamp end);

            local totalCount = #errorLines;
            if totalCount >= ErrorTracker.getMaxUniqueErrors() then
                tt.totalCountText = totalCount .. " (MAX)";
            else
                tt.totalCountText = tostring(totalCount);
            end
            tt.errorLines = errorLines;
        end

        if not tt:getIsVisible() then
            tt:addToUIManager();
            tt:setVisible(true);
        end
    elseif self.errorToolTip and self.errorToolTip:getIsVisible() then
        self.errorToolTip:setVisible(false);
        self.errorToolTip:removeFromUIManager();
        self.errorToolTip.targetErrors = nil;
    end
end);