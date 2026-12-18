local ADDON_NAME, ns = ...
local type, tonumber, setmetatable = type, tonumber, setmetatable
local floor, max = math.floor, math.max

local BarArt = {}
ns.BarArt = BarArt

local MEDIA = "Interface\\AddOns\\" .. (ADDON_NAME or "BayzUI-UnitFrames") .. "\\Media\\"
local FILL = MEDIA .. "fill"
local SLASH = MEDIA .. "slash"
local BADGE = MEDIA .. "badge"
local INK = { 11 / 255, 15 / 255, 20 / 255 }

local TONES = {
    blue   = { 32 / 255, 44 / 255, 54 / 255 },
    orange = { 54 / 255, 42 / 255, 24 / 255 },
    purple = { 39 / 255, 32 / 255, 56 / 255 },
    green  = { 28 / 255, 54 / 255, 42 / 255 },
    red    = { 58 / 255, 28 / 255, 30 / 255 },
    gray   = { 27 / 255, 37 / 255, 46 / 255 },
}

function BarArt.Fill(bar)
    bar:SetStatusBarTexture(FILL)
end

local Cuts = {}
Cuts.__index = Cuts

function Cuts:Place(width, height)
    if type(width) ~= "number" or type(height) ~= "number" then return end
    if width == self.width and height == self.height then return end
    self.width, self.height = width, height
    local count, bar = self.count, self.bar
    local slash = max(5, floor(height * 0.8 + 0.5))
    for i = 1, count - 1 do
        local cut = self[i]
        cut:ClearAllPoints()
        cut:SetSize(slash, height)
        cut:SetPoint("CENTER", bar, "LEFT", floor(i * width / count + 0.5), 0)
    end
end

function Cuts:SetShown(on)
    for i = 1, self.count - 1 do self[i]:SetShown(on and true or false) end
end

function BarArt.Segments(bar, count, layer, sub)
    count = max(2, floor(tonumber(count) or 10))
    local cuts = setmetatable({ bar = bar, count = count }, Cuts)
    for i = 1, count - 1 do
        local cut = bar:CreateTexture(nil, layer or "ARTWORK", nil, sub or 2)
        cut:SetTexture(SLASH)
        cut:SetVertexColor(INK[1], INK[2], INK[3], 1)
        cuts[i] = cut
    end
    return cuts
end

local Badge = {}
Badge.__index = Badge
local RIM = 1

function Badge:SetSize(width, height)
    self.face:SetSize(width, height)
    self.rim:SetSize(width + RIM * 2 + 1, height + RIM * 2)
end

function Badge:SetPoint(point, relativeTo, relativePoint, x, y)
    self.face:ClearAllPoints()
    self.face:SetPoint(point, relativeTo, relativePoint, x or 0, y or 0)
end

function Badge:SetTone(name)
    local c = TONES[name] or TONES.purple
    self.face:SetVertexColor(c[1], c[2], c[3])
end

function Badge:SetShown(on)
    on = on and true or false
    self.face:SetShown(on)
    self.rim:SetShown(on)
end

function BarArt.Badge(host, tone, layer)
    layer = layer or "ARTWORK"
    local rim = host:CreateTexture(nil, layer, nil, 5)
    rim:SetTexture(BADGE)
    rim:SetVertexColor(INK[1], INK[2], INK[3], 1)
    local face = host:CreateTexture(nil, layer, nil, 6)
    face:SetTexture(BADGE)
    rim:SetPoint("CENTER", face, "CENTER", 0, 0)
    local badge = setmetatable({ face = face, rim = rim }, Badge)
    badge:SetTone(tone or "purple")
    return badge
end
