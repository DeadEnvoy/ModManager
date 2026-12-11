require "ISUI/ISPanel"

ResetOverlay = ISPanel:derive("ResetOverlay");

function ResetOverlay:prerender()
    self:drawRect(0, 0, self.width, self.height, self.backgroundColor.a, self.backgroundColor.r, self.backgroundColor.g, self.backgroundColor.b);
end

function ResetOverlay:render()
    local text = getText(self.textKey);
    local stringWidth = getTextManager():MeasureStringX(UIFont.Small, text);
    local textHeight = getTextManager():MeasureStringY(UIFont.Small, text);

    local boxWidth = stringWidth + 40;
    local boxHeight = textHeight + 40;
    local boxX = (self.width - boxWidth) / 2;
    local boxY = (self.height - boxHeight) / 2;

    self:drawRect(boxX, boxY, boxWidth, boxHeight, 1.0, 0, 0, 0);
    self:drawRectBorder(boxX, boxY, boxWidth, boxHeight, self.borderColor.a, self.borderColor.r, self.borderColor.g, self.borderColor.b);

    self:drawText(text, (self.width - stringWidth) / 2, (self.height - textHeight) / 2, 1.0, 1.0, 1.0, 1.0, UIFont.Small);
end

function ResetOverlay:new(textKey)
    local o = ISPanel:new(0, 0, getCore():getScreenWidth(), getCore():getScreenHeight());
    setmetatable(o, self)
    self.__index = self
    o.textKey = textKey;
    o.background = false;
    o.backgroundColor = {r=0, g=0, b=0, a=0.5};
    o.borderColor = {r=0.4, g=0.4, b=0.4, a=1.0};
    o.anchorRight = true;
    o.anchorBottom = true;
    return o
end