-- GearScore (Forever only): one number for a character's equipped gear,
-- shown in the player tooltip, the Armory and the Inspect window.
--
-- Each item scores from its item level and quality, weighted by how much its
-- slot is worth (a two-handed weapon counts double, a trinket a bit over half
-- of a helm). Which line fit applies depends on the quality and the item
-- level (see FitFor), so Classic, TBC and Wrath items each rise steadily and
-- the totals stay on the scale Classic players know. The
-- total is the sum over every equipped slot but the shirt and the tabard.
-- The number is coloured by the average quality of the gear.
local KT = LibStub("AceAddon-3.0"):GetAddon("KullThranUI")
if not (KT and KT.IsForever and KT:IsForever()) then return end

local _G = _G
local floor, max, min, tonumber, type, pcall, pairs, ipairs = math.floor, math.max, math.min, tonumber, type, pcall, pairs, ipairs
local format = string.format

local GS = {}
KT.GearScore = GS

-- How much each equip location weighs in the total.
local SLOT_WEIGHT = {
    INVTYPE_HEAD = 1, INVTYPE_CHEST = 1, INVTYPE_ROBE = 1, INVTYPE_LEGS = 1,
    INVTYPE_SHOULDER = 0.75, INVTYPE_WAIST = 0.75, INVTYPE_FEET = 0.75, INVTYPE_HAND = 0.75,
    INVTYPE_NECK = 0.5625, INVTYPE_WRIST = 0.5625, INVTYPE_FINGER = 0.5625,
    INVTYPE_CLOAK = 0.5625, INVTYPE_TRINKET = 0.5625,
    INVTYPE_2HWEAPON = 2,
    INVTYPE_WEAPON = 1, INVTYPE_WEAPONMAINHAND = 1, INVTYPE_WEAPONOFFHAND = 1,
    INVTYPE_SHIELD = 1, INVTYPE_HOLDABLE = 1,
    INVTYPE_RANGED = 0.3164, INVTYPE_RANGEDRIGHT = 0.3164, INVTYPE_THROWN = 0.3164,
    INVTYPE_RELIC = 0.3164,
}

-- Per quality: score = (itemLevel - offset) / divisor. Poor and common
-- items use the uncommon fit at a tiny scale; legendaries use the epic fit,
-- raised by 30%.
local FIT_LOW = {
    [1] = { 0, 2.25 }, [2] = { 8, 2 }, [3] = { 0.75, 1.8 }, [4] = { 26, 1.2 },
}
local FIT_HIGH = {
    [2] = { 73, 1 }, [3] = { 81.375, 0.8125 }, [4] = { 91.45, 0.65 },
}
-- Classic epics: with FIT_LOW a raid epic of item level 66 would score below
-- a pre-raid rare of 63.
local FIT_EPIC_CLASSIC = { 0.25, 1.6275 }
local SCALE = 1.8618

-- Item level from which each quality leaves FIT_LOW for FIT_HIGH. Without
-- these per-quality limits (one limit of 120 for all) TBC items would barely
-- rise between their first and last tiers.
local HIGH_FIT_FROM = { [2] = 138, [3] = 148, [4] = 168 }
local EPIC_CLASSIC_BELOW = 100

local function FitFor(itemLevel, fitQuality)
    if fitQuality == 4 and itemLevel < EPIC_CLASSIC_BELOW then return FIT_EPIC_CLASSIC end
    local highFrom = HIGH_FIT_FROM[fitQuality]
    if highFrom and itemLevel >= highFrom then return FIT_HIGH[fitQuality] end
    return FIT_LOW[fitQuality]
end

-- Equipment slots counted (shirt 4 and tabard 19 are left out).
local SLOTS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }
local MAIN_HAND, OFF_HAND, RANGED = 16, 17, 18

-- Hunters fight with the ranged weapon: it weighs more, melee weapons less.
local HUNTER_MELEE, HUNTER_RANGED = 0.3164, 5.3224

local function Clean(value)
    if value == nil then return nil end
    if _G.issecretvalue and _G.issecretvalue(value) then return nil end
    if _G.canaccessvalue and not _G.canaccessvalue(value) then return nil end
    return value
end

local function SafeCall(func, ...)
    if type(func) ~= "function" then return nil end
    local ok, a, b, c, d, e, f, g, h, i = pcall(func, ...)
    if not ok then return nil end
    return Clean(a), Clean(b), Clean(c), Clean(d), Clean(e), Clean(f), Clean(g), Clean(h), Clean(i)
end

local GetItemInfo = (_G.C_Item and _G.C_Item.GetItemInfo) or _G.GetItemInfo
local GetItemInfoInstant = (_G.C_Item and _G.C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
local GetDetailedItemLevelInfo = (_G.C_Item and _G.C_Item.GetDetailedItemLevelInfo) or _G.GetDetailedItemLevelInfo

local function RequestItem(itemID)
    itemID = tonumber(itemID)
    if itemID and _G.C_Item and _G.C_Item.RequestLoadItemDataByID then
        pcall(_G.C_Item.RequestLoadItemDataByID, itemID)
    end
end

-- Score of one item link. Returns score, quality, equipLoc; nil while the
-- client has not loaded the item yet (the load is requested).
function GS:GetItemScore(link)
    if type(link) ~= "string" or link == "" then return 0 end
    local name, _, quality, itemLevel, _, _, _, _, equipLoc = SafeCall(GetItemInfo, link)
    if not name then
        RequestItem(SafeCall(GetItemInfoInstant, link))
        return nil
    end
    quality, itemLevel = tonumber(quality), tonumber(itemLevel)
    if quality == 7 then
        -- Heirlooms scale with the wearer: score the level they show now.
        itemLevel = tonumber((SafeCall(GetDetailedItemLevelInfo, link))) or itemLevel
    end
    return self:ScoreItemLevel(itemLevel, quality, equipLoc), quality, equipLoc
end

-- Score of an item from its item level, quality and equip location
-- (INVTYPE_*). Also used by option previews with made-up gear.
function GS:ScoreItemLevel(itemLevel, quality, equipLoc)
    itemLevel, quality = tonumber(itemLevel), tonumber(quality)
    local weight = SLOT_WEIGHT[equipLoc]
    if not (weight and quality and itemLevel) then return 0 end

    local qualityScale, fitQuality = 1, quality
    if quality == 5 or quality == 6 then
        qualityScale, fitQuality = 1.3, 4
    elseif quality <= 1 then
        qualityScale, fitQuality = 0.005, 2
    elseif quality == 7 then
        fitQuality = 3
    end

    local fit = FitFor(itemLevel, fitQuality)
    if not fit then return 0 end
    return max(0, floor(((itemLevel - fit[1]) / fit[2]) * weight * SCALE * qualityScale))
end

-- Item link in an inventory slot. While the client cannot build the full
-- link yet, a plain item link from the item ID: item level and quality come
-- from the item itself, so the score is the same.
local function SlotLink(unit, slot)
    local link = SafeCall(_G.GetInventoryItemLink, unit, slot)
    if type(link) == "string" and link ~= "" then return link end
    local itemID = tonumber((SafeCall(_G.GetInventoryItemID, unit, slot)))
    if itemID and itemID > 0 then
        RequestItem(itemID)
        return "item:" .. itemID
    end
end

local QUALITY_FALLBACK = {
    [0] = { 0.62, 0.62, 0.62 }, [1] = { 1, 1, 1 }, [2] = { 0.12, 1, 0 },
    [3] = { 0, 0.44, 0.87 }, [4] = { 0.64, 0.21, 0.93 }, [5] = { 1, 0.5, 0 },
}

local function QualityRGB(quality)
    local c = _G.ITEM_QUALITY_COLORS and _G.ITEM_QUALITY_COLORS[quality]
    if c and c.r then return c.r, c.g, c.b end
    c = QUALITY_FALLBACK[quality] or QUALITY_FALLBACK[1]
    return c[1], c[2], c[3]
end

-- Colour for an average quality (2.4 = between uncommon and rare, nearer
-- uncommon): a blend of the two quality colours around it.
function GS:GetQualityColor(averageQuality)
    averageQuality = min(5, max(0, tonumber(averageQuality) or 1))
    local low = floor(averageQuality)
    local high = min(5, low + 1)
    local t = averageQuality - low
    local r1, g1, b1 = QualityRGB(low)
    local r2, g2, b2 = QualityRGB(high)
    return r1 + (r2 - r1) * t, g1 + (g2 - g1) * t, b1 + (b2 - b1) * t
end

-- The equipped items of a unit, read once: an inspected unit's data is gone
-- after ClearInspectPlayer, but its links can still be scored later.
-- Returns nil when the unit has no equipped item data at all.
function GS:Snapshot(unit)
    if not unit or not SafeCall(_G.UnitExists, unit) then return nil end
    local _, classFile = SafeCall(_G.UnitClass, unit)
    local links, any = {}, false
    for _, slot in ipairs(SLOTS) do
        local link = SlotLink(unit, slot)
        if link then links[slot], any = link, true end
    end
    if not any then return nil end
    return { links = links, hunter = classFile == "HUNTER" }
end

-- Score of a snapshot. Returns score, r, g, b, complete; complete is false
-- while some item is still loading (score it again a moment later).
function GS:Score(snapshot)
    if type(snapshot) ~= "table" or type(snapshot.links) ~= "table" then return nil end
    local scores, equipLocs = {}, {}
    local complete = true
    local qualitySum, weightSum = 0, 0

    for slot, link in pairs(snapshot.links) do
        local score, quality, equipLoc = self:GetItemScore(link)
        if score == nil then
            complete = false
        else
            scores[slot], equipLocs[slot] = score, equipLoc
            local weight = SLOT_WEIGHT[equipLoc]
            if weight and quality then
                qualitySum = qualitySum + min(quality, 5) * weight
                weightSum = weightSum + weight
            end
        end
    end

    -- Two two-handers at once: each counts half. These factors are applied
    -- to the whole item scores and only the total is rounded down.
    if equipLocs[MAIN_HAND] == "INVTYPE_2HWEAPON" and equipLocs[OFF_HAND] == "INVTYPE_2HWEAPON" then
        scores[MAIN_HAND] = scores[MAIN_HAND] * 0.5
        scores[OFF_HAND] = scores[OFF_HAND] * 0.5
    end
    if snapshot.hunter then
        if scores[MAIN_HAND] then scores[MAIN_HAND] = scores[MAIN_HAND] * HUNTER_MELEE end
        if scores[OFF_HAND] then scores[OFF_HAND] = scores[OFF_HAND] * HUNTER_MELEE end
        if scores[RANGED] then scores[RANGED] = scores[RANGED] * HUNTER_RANGED end
    end

    local total = 0
    for _, score in pairs(scores) do total = total + score end
    total = floor(total)

    local r, g, b = self:GetQualityColor(weightSum > 0 and (qualitySum / weightSum) or 1)
    return total, r, g, b, complete
end

-- GearScore of a unit ("player", or an inspected unit after INSPECT_READY):
-- score, r, g, b, complete. nil without equipped item data.
function GS:GetUnitScore(unit)
    return self:Score(self:Snapshot(unit))
end

-- "|cffrrggbb1234|r"
function GS:Format(score, r, g, b)
    score = tonumber(score)
    if not score then return nil end
    return format("|cff%02x%02x%02x%d|r", floor((r or 1) * 255 + 0.5), floor((g or 1) * 255 + 0.5),
        floor((b or 1) * 255 + 0.5), score)
end

-- Formatted GearScore of a snapshot or a unit, or nil. Second value:
-- complete (see GS:Score).
function GS:GetText(snapshot)
    local score, r, g, b, complete = self:Score(snapshot)
    if not score then return nil, false end
    return self:Format(score, r, g, b), complete
end

function GS:GetUnitText(unit)
    return self:GetText(self:Snapshot(unit))
end

-- Formatted GearScore of made-up gear for option previews: a list of
-- { itemLevel, quality, equipLoc }.
function GS:GetPreviewText(items)
    if type(items) ~= "table" then return nil end
    local total, qualitySum, weightSum = 0, 0, 0
    for _, item in ipairs(items) do
        total = total + self:ScoreItemLevel(item[1], item[2], item[3])
        local weight, quality = SLOT_WEIGHT[item[3]], tonumber(item[2])
        if weight and quality then
            qualitySum = qualitySum + min(quality, 5) * weight
            weightSum = weightSum + weight
        end
    end
    return self:Format(total, self:GetQualityColor(weightSum > 0 and (qualitySum / weightSum) or 1))
end
