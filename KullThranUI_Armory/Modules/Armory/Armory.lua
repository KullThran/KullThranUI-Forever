local _, ns = ...
local KT = LibStub("AceAddon-3.0"):GetAddon("KullThranUI")
local AR = KT:NewModule("Armory", "AceEvent-3.0", "AceHook-3.0")
-- Visual Style tokens and drawing, for code outside this addon (the core
-- addon's ArmoryProgressBridge tab bar reaches them through the module).
AR.Styles, AR.StatStyle = ns.ArmoryStyles, ns.ArmoryStatStyle
-- KUI localization helper (resolved at call time; falls back to the raw text)
local function LText(text)
    if type(text) ~= "string" then return text end
    local L = KT and KT.GetLocale and KT:GetLocale()
    if L and L[text] ~= nil then return L[text] end
    return text
end

-- Cache WoW Globals
local _G = _G
local pairs, select, tonumber = pairs, select, tonumber
local issecretvalue = issecretvalue
local securecallfunction = securecallfunction
local GetInventoryItemLink = GetInventoryItemLink
local GetInventoryItemQuality = GetInventoryItemQuality
local GetAverageItemLevel = GetAverageItemLevel
local GetItemInfo = GetItemInfo
local C_Item = C_Item
local C_TooltipInfo = C_TooltipInfo

local GetBuildInfo = GetBuildInfo

-- Forever deliberately reports itself as mainline in several API checks, so
-- the TOC interface is the reliable flavor discriminator for this module.
local ARMORY_INTERFACE_VERSION = GetBuildInfo and select(4, GetBuildInfo()) or nil
local IS_FOREVER = tonumber(ARMORY_INTERFACE_VERSION) == 16001 or tonumber(ARMORY_INTERFACE_VERSION) == 160001
local ItemLocation = ItemLocation
local UnitClass = UnitClass
local UnitName = UnitName
local UnitPVPName = UnitPVPName
local UnitLevel = UnitLevel
local GetZoneText = GetZoneText
local C_ChallengeMode = C_ChallengeMode
local C_ClassColor = C_ClassColor
local MenuUtil = MenuUtil
local GetSpecialization = type(GetSpecialization) == "function" and GetSpecialization or function() return nil end
local GetSpecializationInfo = type(GetSpecializationInfo) == "function" and GetSpecializationInfo or function() return nil end
local UnitStat = UnitStat
local UnitArmor = UnitArmor
local UnitResistance = UnitResistance
local GetCritChance = GetCritChance
local GetHaste = GetHaste
local UnitSpellHaste = UnitSpellHaste
local GetMasteryEffect = GetMasteryEffect
local GetVersatilityBonus = GetVersatilityBonus
local GetCombatRatingBonus = GetCombatRatingBonus
local GetLifesteal = GetLifesteal
local GetAvoidance = GetAvoidance
local GetSpeed = GetSpeed
local GetUnitSpeed = GetUnitSpeed
local UnitSpeed = UnitSpeed
local CR_VERSATILITY_DAMAGE_DONE = CR_VERSATILITY_DAMAGE_DONE
local GetDodgeChance = GetDodgeChance
local GetParryChance = GetParryChance
local GetBlockChance = GetBlockChance
local SetPortraitTexture = SetPortraitTexture
local GetPersonalRatedInfo = GetPersonalRatedInfo
local C_PvP = C_PvP

-- RUTAS DE TEXTURAS
local TEXTURE_PATH = "Interface\\AddOns\\KullThranUI\\Modules\\Armory\\Armory Textures\\"
local STATS_TEXTURE_PATH = "Interface\\AddOns\\KullThranUI\\Libraries\\KUITextures\\"
local ICON_PATH = "Interface\\AddOns\\KullThranUI\\Libraries\\texture\\media\\icons\\"
local DEFAULT_BACKGROUND_FILE = "Space.blp"

-- TEXTURAS ESPECIFICAS
local TITLE_STRIPE = STATS_TEXTURE_PATH .. "title_background_png.tga"
local PANEL_BG = STATS_TEXTURE_PATH .. "KUISettingsSurface.png"
local ARMORY_PANEL_BG = STATS_TEXTURE_PATH .. "KUISettingsSurface.png"
local ARMORY_PANEL_ASPECT = 583 / 1024
local STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"

-- Route any font name/path through the locale-aware resolver so Latin-only
-- faces (Friz Quadrata, FRIZQT__, Avant Garde) can never paint tofu on
-- non-Latin languages; on Latin locales raw paths are kept raw.
local function SafeFont(nameOrPath, fallback)
    if KT and KT.ResolveFontForLocale then
        return KT:ResolveFontForLocale(nameOrPath, fallback or STANDARD_TEXT_FONT)
    end
    return (LSM and nameOrPath and LSM:Fetch("font", nameOrPath)) or fallback or STANDARD_TEXT_FONT
end
local WHITE8X8 = "Interface\\Buttons\\WHITE8X8"
local ARMORY_HEADER_GOLD = { r = 0.94, g = 0.78, b = 0.29, a = 1 }
local ARMORY_ILVL_PURPLE_LEGACY = { r = 0.72, g = 0.46, b = 0.96, a = 1 }
local ARMORY_ILVL_PURPLE = { r = 0.7568627451, g = 0.00, b = 1.00, a = 1 }
local ARMORY_PVP_ILVL_COLOR = { r = 0.00, g = 0.50, b = 1.00, a = 1 }
local ARMORY_ATTRIBUTE_COLOR_LEGACY = { r = 0.93, g = 0.58, b = 0.34, a = 1 }
local ARMORY_ATTRIBUTE_COLOR = { r = 1.00, g = 0.4823529412, b = 0.00, a = 1 }
local ARMORY_ENHANCEMENT_COLOR_LEGACY = { r = 0.36, g = 0.82, b = 0.74, a = 1 }
local ARMORY_ENHANCEMENT_COLOR = { r = 0.00, g = 1.00, b = 0.6156862745, a = 1 }
local ARMORY_SECONDARY_COLOR = { r = 1.00, g = 0.96, b = 0.41, a = 1 }
local ARMORY_DEFENSE_COLOR = { r = 0.00, g = 0.44, b = 0.87, a = 1 }
local ARMORY_ARMOR_COLOR = { r = 0.2, g = 0.6588235294, b = 0.9019607843, a = 1 }
local ARMORY_GENERAL_COLOR = { r = 0.60, g = 0.60, b = 0.60, a = 1 }
local ARMORY_ATTACK_COLOR = { r = 1.00, g = 0.41, b = 0.70, a = 1 }
local ARMORY_PURPLE_COLOR = { r = 0.64, g = 0.21, b = 0.93, a = 1 }
local ARMORY_PINK_COLOR = { r = 0.9882352941, g = 0.6745098039, b = 0.6745098039, a = 1 }
local ARMORY_HEADER_ATTRIBUTE = { r = 1.00, g = 0.64, b = 0.00, a = 1 }
local ARMORY_HEADER_SECONDARY = { r = 0.50, g = 0.78, b = 0.50, a = 1 }
local ARMORY_HEADER_DEFENSE = { r = 0.41, g = 0.80, b = 0.94, a = 1 }
local ARMORY_HEADER_GENERAL = { r = 0.75, g = 0.75, b = 0.75, a = 1 }
local STATS_TABS_RESERVED_HEIGHT = 36
local ARMORY_STATS_PANEL_WIDTH = 245
local ARMORY_STATS_PANEL_DEFAULT_RIGHT_OFFSET = 6
local ARMORY_HEADER_NAME_MAX_WIDTH = 290

local ENCHANT_QUALITY_ICON_PATTERN = "(|A.-|a)"

local function SafeArmoryNumber(value)
    if value == nil then
        return nil
    end

    if issecretvalue and issecretvalue(value) then
        if not securecallfunction then
            return nil
        end

        local extracted = securecallfunction(function(v)
            return tonumber(v)
        end, value)

        if extracted == nil or (issecretvalue and issecretvalue(extracted)) then
            return nil
        end

        return extracted
    end

    return tonumber(value)
end

local function SafeArmoryNumberCall(func, ...)
    if not func then
        return nil, nil, nil, nil, nil
    end

    local ok, a, b, c, d, e = pcall(func, ...)
    if not ok then
        return nil, nil, nil, nil, nil
    end

    return SafeArmoryNumber(a), SafeArmoryNumber(b), SafeArmoryNumber(c), SafeArmoryNumber(d), SafeArmoryNumber(e)
end

local function ArmoryLabel(icon, text, fallback)
    return (type(icon) == "string" and icon or "") .. (text or fallback or "")
end

local function ArmoryDamageClass(nameToken, enumName)
    local damageClass = _G.Enum and _G.Enum.Damageclass and _G.Enum.Damageclass[enumName]
    local name = _G[nameToken]
    if damageClass == nil or type(name) ~= "string" or name == "" then
        return nil
    end
    return { damageClass = damageClass, name = name }
end
-- Forever's localized PaperDollFrameStats can expose SPELL_STAT*_NAME
-- (for example "Fuerza") without creating the matching *_TOOLTIP globals.
-- Blizzard's PaperDollFrame_SetStatTooltip2 formats those globals directly,
-- so provide aliases only when they are absent, during addon initialization.
local function EnsurePaperDollStatTooltipLocales()
    local statTokens = { "STRENGTH", "AGILITY", "STAMINA", "INTELLECT", "SPIRIT" }
    local classTokens = {
        "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST",
        "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "MONK", "DRUID",
    }
    local safeFallback = "Additional stat information is unavailable."

    for index, englishToken in ipairs(statTokens) do
        local localizedName = _G["SPELL_STAT" .. index .. "_NAME"]
        if type(localizedName) == "string" and localizedName ~= "" then
            local localizedToken = strupper(localizedName)
            if localizedToken ~= englishToken then
                local defaultKey = "DEFAULT_" .. localizedToken .. "_TOOLTIP"
                local defaultText = _G["DEFAULT_" .. englishToken .. "_TOOLTIP"] or safeFallback
                if not _G[defaultKey] then
                    _G[defaultKey] = defaultText
                end

                for _, classToken in ipairs(classTokens) do
                    local localizedKey = classToken .. "_" .. localizedToken .. "_TOOLTIP"
                    if not _G[localizedKey] then
                        _G[localizedKey] = _G[classToken .. "_" .. englishToken .. "_TOOLTIP"] or defaultText
                    end
                end
            end
        end
    end
end

-- GetSpeed is the tertiary Speed stat, not total movement. Use the run-speed
-- result from GetUnitSpeed and normalize the 7 yards/sec base to 100%.
local ARMORY_BASE_RUN_SPEED = 7
local function GetArmorySpeedPercent()
    local _, runSpeed = SafeArmoryNumberCall(GetUnitSpeed or UnitSpeed, 'player')
    if runSpeed and runSpeed > 0 then
        return (runSpeed / ARMORY_BASE_RUN_SPEED) * 100
    end

    local unitSpeed = SafeArmoryNumberCall(UnitSpeed, "player")
    if unitSpeed and unitSpeed > 0 then
        return (unitSpeed / ARMORY_BASE_RUN_SPEED) * 100
    end

    return nil
end
local function GetArmoryHastePercent()
    -- UnitSpellHaste matches the character-sheet value and
    -- includes the current haste effects more reliably than GetHaste alone.
    local haste = SafeArmoryNumberCall(UnitSpellHaste, "player")
    if haste ~= nil then
        return haste
    end

    return SafeArmoryNumberCall(GetHaste)
end
local function GetArmoryAccentColor(alpha)
    local skin = KT and KT.db and KT.db.profile and KT.db.profile.skin or nil
    if skin and skin.armoryColorMode == "custom" and skin.armoryColor then
        local c = skin.armoryColor
        return c.r or 1, c.g or 0, c.b or 0.3333333333, alpha or c.a or 1
    end
    if KT and KT.GetStyleAccentRGB then
        local r, g, b = KT:GetStyleAccentRGB()
        return r or 1, g or 0, b or 0.3333333333, alpha or 1
    end
    return KT.C_R or 1, KT.C_G or 0, KT.C_B or 0.3333333333, alpha or 1
end

local function ApplyArmoryTextureGradient(texture, orientation, startR, startG, startB, startA, endR, endG, endB, endA)
    if not texture then
        return
    end

    texture:SetTexture(WHITE8X8)
    if texture.SetGradientAlpha then
        texture:SetGradientAlpha(
            orientation or "HORIZONTAL",
            startR or 1, startG or 1, startB or 1, startA or 1,
            endR or 1, endG or 1, endB or 1, endA or 1
        )
    else
        texture:SetColorTexture(startR or 1, startG or 1, startB or 1, math.max(startA or 0, endA or 0))
    end
end

local function ApplyArmoryPanelTexture(texture)
    if not texture then
        return
    end

    local ok = false
    if texture.SetTexture then
        local success, result = pcall(texture.SetTexture, texture, ARMORY_PANEL_BG)
        ok = success and result ~= false
    end

    if not ok and texture.SetTexture then
        texture:SetTexture(PANEL_BG)
    end

    texture:SetBlendMode("BLEND")
    texture:SetVertexColor(1, 1, 1, 1)
end

local function LayoutArmoryPanelTexture(texture, parent)
    if not (texture and parent) then
        return
    end

    local width = parent.GetWidth and parent:GetWidth() or 0
    local height = parent.GetHeight and parent:GetHeight() or 0
    if width <= 0 or height <= 0 then
        texture:ClearAllPoints()
        texture:SetAllPoints(parent)
        if texture.SetTexCoord then
            texture:SetTexCoord(0, 1, 0, 1)
        end
        return
    end

    texture:ClearAllPoints()
    if texture.SetTexCoord then
        texture:SetTexCoord(0, 1, 0, 1)
    end

    local targetWidth = height * ARMORY_PANEL_ASPECT
    if targetWidth >= width then
        texture:SetPoint("TOP", parent, "TOP", 0, 0)
        texture:SetPoint("BOTTOM", parent, "BOTTOM", 0, 0)
        texture:SetWidth(targetWidth)
    else
        local targetHeight = width / ARMORY_PANEL_ASPECT
        texture:SetPoint("LEFT", parent, "LEFT", 0, 0)
        texture:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
        texture:SetHeight(targetHeight)
        texture:SetPoint("CENTER", parent, "CENTER", 0, 0)
    end
end

local function IsApproxColor(color, r, g, b, a)
    if type(color) ~= "table" then
        return false
    end

    local epsilon = 0.02
    return math.abs((color.r or 0) - r) <= epsilon
        and math.abs((color.g or 0) - g) <= epsilon
        and math.abs((color.b or 0) - b) <= epsilon
        and math.abs((color.a or 1) - (a or 1)) <= epsilon
end

local function CopyColor(color)
    return { r = color.r or 1, g = color.g or 1, b = color.b or 1, a = color.a or 1 }
end

local function PromoteColor(profile, key, targetColor, legacyColor)
    if type(profile) ~= "table" then
        return
    end

    local color = profile[key]
    if color == nil
        or (legacyColor and IsApproxColor(color, legacyColor.r, legacyColor.g, legacyColor.b, legacyColor.a))
        or IsApproxColor(color, ARMORY_HEADER_GOLD.r, ARMORY_HEADER_GOLD.g, ARMORY_HEADER_GOLD.b, ARMORY_HEADER_GOLD.a)
    then
        profile[key] = CopyColor(targetColor)
    end
end

local function LayoutHeaderSideLines(leftLine, rightLine, label, parent, color)
    if not (leftLine and rightLine and label and parent) then
        return
    end

    local parentWidth = parent.GetWidth and parent:GetWidth() or 180
    local labelWidth = label.GetStringWidth and label:GetStringWidth() or 0
    local gap = math.max(10, math.floor(parentWidth * 0.06))
    local lineWidth = math.max(0, math.floor((parentWidth - labelWidth - (gap * 2)) / 2))
    local labelHalfWidth = math.floor((labelWidth or 0) / 2)
    local r = (color and color.r) or 1
    local g = (color and color.g) or 1
    local b = (color and color.b) or 1
    local a = ((color and color.a) or 1) * 0.82

    leftLine:ClearAllPoints()
    leftLine:SetSize(lineWidth, 2)
    leftLine:SetPoint("RIGHT", label, "CENTER", -(labelHalfWidth + gap), 0)
    leftLine:SetTexture(WHITE8X8)
    leftLine:SetColorTexture(r, g, b, a)
    leftLine:SetShown(lineWidth >= 8)

    rightLine:ClearAllPoints()
    rightLine:SetSize(lineWidth, 2)
    rightLine:SetPoint("LEFT", label, "CENTER", labelHalfWidth + gap, 0)
    rightLine:SetTexture(WHITE8X8)
    rightLine:SetColorTexture(r, g, b, a)
    rightLine:SetShown(lineWidth >= 8)
end

local function EnsureArmoryColorDefaults(profile)
    if type(profile) ~= "table" then
        return
    end

    -- Forzar nuevos valores de colores (sobrescribe perfiles existentes)
    profile.statFontSize = 11
    profile.armorColor = CopyColor(ARMORY_ARMOR_COLOR)
    profile.leechColor = CopyColor(ARMORY_PINK_COLOR)
    profile.avoidanceColor = CopyColor(ARMORY_PINK_COLOR)
    profile.speedColor = CopyColor(ARMORY_PINK_COLOR)

    if profile.showAvgIlvlPvP == nil then profile.showAvgIlvlPvP = true end
    if profile.avgIlvlPvPShowLabel == nil then profile.avgIlvlPvPShowLabel = true end
    if profile.avgIlvlPvPDecimals == nil then profile.avgIlvlPvPDecimals = false end
    profile.avgIlvlPvPFont = profile.avgIlvlPvPFont or profile.avgIlvlFont or profile.statFont or "Friz Quadrata TT"
    profile.avgIlvlPvPFontSize = tonumber(profile.avgIlvlPvPFontSize) or 10
    profile.avgIlvlPvPOutline = profile.avgIlvlPvPOutline or "OUTLINE"
    profile.avgIlvlPvPColor = profile.avgIlvlPvPColor or CopyColor(ARMORY_PVP_ILVL_COLOR)
    profile.avgIlvlPvPOffsetX = tonumber(profile.avgIlvlPvPOffsetX) or 0
    profile.avgIlvlPvPOffsetY = tonumber(profile.avgIlvlPvPOffsetY) or -2

    PromoteColor(profile, "avgIlvlColor", ARMORY_ILVL_PURPLE, ARMORY_ILVL_PURPLE_LEGACY)
    PromoteColor(profile, "itemLevelColor", ARMORY_ILVL_PURPLE, ARMORY_ILVL_PURPLE_LEGACY)
    PromoteColor(profile, "attrColor", ARMORY_ATTRIBUTE_COLOR, ARMORY_ATTRIBUTE_COLOR_LEGACY)
    PromoteColor(profile, "strengthColor", ARMORY_ATTRIBUTE_COLOR, ARMORY_ATTRIBUTE_COLOR_LEGACY)
    PromoteColor(profile, "agilityColor", ARMORY_ATTRIBUTE_COLOR, ARMORY_ATTRIBUTE_COLOR_LEGACY)
    PromoteColor(profile, "intellectColor", ARMORY_ATTRIBUTE_COLOR, ARMORY_ATTRIBUTE_COLOR_LEGACY)
    PromoteColor(profile, "staminaColor", ARMORY_ATTRIBUTE_COLOR, ARMORY_ATTRIBUTE_COLOR_LEGACY)
    PromoteColor(profile, "enchantColor", ARMORY_ENHANCEMENT_COLOR, ARMORY_ENHANCEMENT_COLOR_LEGACY)
    PromoteColor(profile, "enhColor", ARMORY_ENHANCEMENT_COLOR, ARMORY_ENHANCEMENT_COLOR_LEGACY)
    PromoteColor(profile, "critColor", ARMORY_ENHANCEMENT_COLOR, ARMORY_ENHANCEMENT_COLOR_LEGACY)
    PromoteColor(profile, "hasteColor", ARMORY_ENHANCEMENT_COLOR, ARMORY_ENHANCEMENT_COLOR_LEGACY)
    PromoteColor(profile, "masteryColor", ARMORY_ENHANCEMENT_COLOR, ARMORY_ENHANCEMENT_COLOR_LEGACY)
    PromoteColor(profile, "versatilityColor", ARMORY_ENHANCEMENT_COLOR, ARMORY_ENHANCEMENT_COLOR_LEGACY)
    PromoteColor(profile, "dodgeColor", ARMORY_ENHANCEMENT_COLOR, ARMORY_ENHANCEMENT_COLOR_LEGACY)
    PromoteColor(profile, "parryColor", ARMORY_ENHANCEMENT_COLOR, ARMORY_ENHANCEMENT_COLOR_LEGACY)
    PromoteColor(profile, "blockColor", ARMORY_ENHANCEMENT_COLOR, ARMORY_ENHANCEMENT_COLOR_LEGACY)

    profile.ilvlHeaderColor = CopyColor(ARMORY_HEADER_GOLD)
    profile.attrHeaderColor = CopyColor(ARMORY_HEADER_ATTRIBUTE)
    profile.enhHeaderColor = CopyColor(ARMORY_HEADER_SECONDARY)
end

local function GetUnifiedHeaderColor(profile)
    local color = profile and profile.ilvlHeaderColor or nil
    if type(color) == "table" then
        return color
    end
    return ARMORY_HEADER_GOLD
end

-- Slots de equipamiento
local SLOT_IDS = {
    ["HeadSlot"] = 1, ["NeckSlot"] = 2, ["ShoulderSlot"] = 3, ["ShirtSlot"] = 4, ["ChestSlot"] = 5,
    ["WaistSlot"] = 6, ["LegsSlot"] = 7, ["FeetSlot"] = 8, ["WristSlot"] = 9, ["HandsSlot"] = 10,
    ["Finger0Slot"] = 11, ["Finger1Slot"] = 12, ["Trinket0Slot"] = 13, ["Trinket1Slot"] = 14,
    ["BackSlot"] = 15, ["MainHandSlot"] = 16, ["SecondaryHandSlot"] = 17, ["TabardSlot"] = 19,
}

-- Lista de fondos
local BACKGROUND_LIST = {
    { key = "CLASS",    name = "Class (Automatic)", file = nil },
    { key = "SPACE",    name = "Space / Cosmos",    file = "Space.blp" },
    { key = "CASTLE",   name = "Castle (Alliance)",  file = "Castle.blp" },
    { key = "EMPIRE",   name = "Empire (Horde)",     file = "TheEmpire.blp" },
    { key = "KYRIAN",   name = "Bastion (Kyrian)",    file = "Cov_Kyrian.blp" },
    { key = "NECRO",    name = "Necrolords",        file = "Cov_Necrolords.blp" },
    { key = "NIGHTFAE", name = "Night Fae",  file = "Cov_NightFae.blp" },
    { key = "VENTHYR",  name = "Venthyr",             file = "Cov_Venthyr.blp" },
    { key = "DK",       name = "Death Knight",    file = "DEATHKNIGHT.blp" },
    { key = "HUNTER",   name = "Hunter",             file = "HUNTER.blp" },
    { key = "MAGE",     name = "Mage",                file = "MAGE.blp" },
    { key = "WARRIOR",  name = "Warrior",            file = "WARRIOR.blp" },
    { key = "ROGUE",    name = "Rogue",              file = "ROGUE.blp" },
    { key = "DRUID",    name = "Druid",              file = "DRUID.blp" },
    { key = "SHAMAN",   name = "Shaman",              file = "SHAMAN.blp" },
    { key = "PRIEST",   name = "Priest",           file = "PRIEST.blp" },
    { key = "WARLOCK",  name = "Warlock",               file = "WARLOCK.blp" },
    { key = "PALADIN",  name = "Paladin",             file = "PALADIN.blp" },
    { key = "MONK",     name = "Monk",               file = "MONK.blp" },
    { key = "DH",       name = "Demon Hunter",    file = "DEMONHUNTER.blp" },
    { key = "EVOKER",   name = "Evoker",            file = DEFAULT_BACKGROUND_FILE },
}

local CLASS_BACKGROUND_FILES = {
    DEATHKNIGHT = "DEATHKNIGHT.blp",
    DEMONHUNTER = "DEMONHUNTER.blp",
    DRUID = "DRUID.blp",
    EVOKER = DEFAULT_BACKGROUND_FILE,
    HUNTER = "HUNTER.blp",
    MAGE = "MAGE.blp",
    MONK = "MONK.blp",
    PALADIN = "PALADIN.blp",
    PRIEST = "PRIEST.blp",
    ROGUE = "ROGUE.blp",
    SHAMAN = "SHAMAN.blp",
    WARLOCK = "WARLOCK.blp",
    WARRIOR = "WARRIOR.blp",
}

function AR:OnInitialize()
    EnsurePaperDollStatTooltipLocales()
    local LSM = LibStub("LibSharedMedia-3.0", true)
    if LSM then
        LSM:Register("background", "KullThran Armory", PANEL_BG)
    end

    if not KT.db.profile.armory then
        KT.db.profile.armory = {
            scale = 1.05,
            showIlvl = true, ilvlSize = 12, ilvlColorByRarity = true, ilvlColor = {r=1, g=1, b=1, a=1},
            slotFrame = { tintByQuality = true },
            ilvlHeaderColor = {r=0.94, g=0.78, b=0.29, a=1},
            showAvgIlvl = true, avgIlvlDecimals = true, avgIlvlColor = {r=0.7568627451, g=0.00, b=1.00, a=1},
            showAvgIlvlPvP = true, avgIlvlPvPShowLabel = true, avgIlvlPvPDecimals = false,
            avgIlvlPvPFont = "Friz Quadrata TT", avgIlvlPvPFontSize = 10, avgIlvlPvPOutline = "OUTLINE",
            avgIlvlPvPColor = {r=0.00, g=0.50, b=1.00, a=1}, avgIlvlPvPOffsetX = 0, avgIlvlPvPOffsetY = -2,
            showEnchant = true, enchantSize = 10, enchantFont = "Friz Quadrata TT", enchantColor = {r=0.00, g=1.00, b=0.6156862745, a=1},
            enchantX = 0, enchantY = 2, avgIlvlFontSize = 20,

            -- Opciones de Puntuación M+
            scoreType = "M+",
            scoreFont = "Friz Quadrata TT", scoreSize = 22, scoreOutline = "OUTLINE",

            colorStats = true,
            secondaryStatDisplayMode = "percent",
            statFont = "Friz Quadrata TT", statFontSize = 11,
            statSpacing = 3,
            statsTexture = "KullThran Armory",
            statsColor = {r=0.85, g=0.85, b=0.9, a=1},
            itemLevelColor = {r=0.7568627451, g=0.00, b=1.00, a=1},
            attrColor = {r=1.00, g=0.4823529412, b=0.00, a=1},
            attrHeaderColor = {r=1.00, g=0.64, b=0.00, a=1},
            enhColor = {r=0.00, g=1.00, b=0.6156862745, a=1},
            enhHeaderColor = {r=0.50, g=0.78, b=0.50, a=1},
            strengthColor = {r=1.00, g=0.4823529412, b=0.00, a=1},
            agilityColor = {r=1.00, g=0.4823529412, b=0.00, a=1},
            intellectColor = {r=1.00, g=0.4823529412, b=0.00, a=1},
            staminaColor = {r=1.00, g=0.4823529412, b=0.00, a=1},
            armorColor = {r=0.2, g=0.6588235294, b=0.9019607843, a=1},
            healthColor = {r=1.00, g=0.4823529412, b=0.00, a=1},
            manaColor = {r=1.00, g=0.4823529412, b=0.00, a=1},
            critColor = {r=1.00, g=0.96, b=0.41, a=1},
            hasteColor = {r=1.00, g=0.96, b=0.41, a=1},
            masteryColor = {r=1.00, g=0.96, b=0.41, a=1},
            versatilityColor = {r=1.00, g=0.96, b=0.41, a=1},
            attackPowerColor = {r=1.00, g=0.41, b=0.70, a=1},
            attackSpeedColor = {r=1.00, g=0.41, b=0.70, a=1},
            spellPowerColor = {r=1.00, g=0.41, b=0.70, a=1},
            leechColor = {r=0.9882352941, g=0.6745098039, b=0.6745098039, a=1},
            avoidanceColor = {r=0.9882352941, g=0.6745098039, b=0.6745098039, a=1},
            speedColor = {r=0.9882352941, g=0.6745098039, b=0.6745098039, a=1},
            dodgeColor = {r=0.00, g=0.44, b=0.87, a=1},
            parryColor = {r=0.00, g=0.44, b=0.87, a=1},
            blockColor = {r=0.00, g=0.44, b=0.87, a=1},
            showStrengthLabel = true,
            showAgilityLabel = true,
            showIntellectLabel = true,
            showStaminaLabel = true,
            showArmorLabel = true,
            showCritLabel = true,
            showHasteLabel = true,
            showMasteryLabel = true,
            showVersatilityLabel = true,
            showLeechLabel = true,
            showAvoidanceLabel = true,
            showSpeedLabel = true,
            showDodgeLabel = true,
            showParryLabel = true,
            showBlockLabel = true,
            backgroundType = "CLASS",
            showPortrait = false,
        }
    end
    EnsureArmoryColorDefaults(KT.db.profile.armory)
    self.db = KT.db.profile.armory
    self.db.secondaryStatDisplayMode = self.db.secondaryStatDisplayMode or "percent"
end

local HideNativeArmoryStats

function AR:OnEnable()
    if not self.db.enable then return end

    if _G.CharacterFrame then
        _G.CharacterFrame:SetScale(self.db.scale)

        -- Ocultar textos de Blizzard
        if _G.CharacterFrame.TitleText then
             _G.CharacterFrame.TitleText:Hide()

        end
        -- Modern clients keep the name in TitleContainer; the header already shows
        -- it on the Character tab. Reputation and Currency keep their title.
        local titleText = _G.CharacterFrame.TitleContainer and _G.CharacterFrame.TitleContainer.TitleText
        local paperDoll = _G.PaperDollFrame
        if titleText and paperDoll and not paperDoll._ktTitleHook then
            paperDoll._ktTitleHook = true
            local function SyncTitle() titleText:SetAlpha(paperDoll:IsShown() and 0 or 1) end
            paperDoll:HookScript("OnShow", SyncTitle)
            paperDoll:HookScript("OnHide", SyncTitle)
            -- Blizzard recolours the title here, which brings its alpha back.
            if _G.CharacterFrame.UpdateTitle then
                hooksecurefunc(_G.CharacterFrame, "UpdateTitle", SyncTitle)
            end
            SyncTitle()
        end
        if _G.CharacterLevelText then
             _G.CharacterLevelText:Hide()

        end
        if _G.CharacterNameText then _G.CharacterNameText:Hide() end

        -- Ocultar retrato nativo
        if _G.CharacterFramePortrait then
            if not self.db.showPortrait then _G.CharacterFramePortrait:Hide() end

        end

        -- Crear Cabecera Personalizada
        self:CreateHeader()
    end


    self:RegisterEvent("UNIT_PORTRAIT_UPDATE", "UpdateHeader")
    self:RegisterEvent("UNIT_MODEL_CHANGED", "UpdateHeader")
    self:RegisterEvent("UPDATE_SHAPESHIFT_FORM", "UpdateHeader")
    self:RegisterEvent("PLAYER_ENTERING_WORLD")
    self:RegisterEvent("ZONE_CHANGED", "UpdateHeader")
    self:RegisterEvent("ZONE_CHANGED_NEW_AREA", "UpdateHeader")
    self:RegisterEvent("PLAYER_LEVEL_UP", "UpdateHeader")
    self:RegisterEvent("UNIT_NAME_UPDATE", "OnUnitNameUpdate")
    self:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", "RefreshEquippedItems")
    self:RegisterEvent("UNIT_INVENTORY_CHANGED", "RefreshEquippedItems")

    self:RegisterEvent('PLAYER_MOUNT_DISPLAY_CHANGED', 'RefreshMovementStats')
    self:RegisterEvent('UNIT_AURA', 'RefreshStatsEvent')
    self:RegisterEvent('UNIT_STATS', 'RefreshStatsEvent')
    self:RegisterEvent('UNIT_ATTACK', 'RefreshStatsEvent')
    self:RegisterEvent('UNIT_RANGED_ATTACK_POWER', 'RefreshStatsEvent')
    self:RegisterEvent('UNIT_RESISTANCES', 'RefreshStatsEvent')
    self:RegisterEvent('UNIT_ATTACK_SPEED', 'RefreshStatsEvent')
    self:RegisterEvent('UNIT_SPELL_HASTE', 'RefreshStatsEvent')
    self:RegisterEvent('UNIT_MAXHEALTH', 'RefreshStatsEvent')
    self:RegisterEvent('PLAYER_DAMAGE_DONE_MODS', 'RefreshStatsEvent')
    self:RegisterEvent('SPELL_POWER_CHANGED', 'RefreshStatsEvent')
    self:RegisterEvent('COMBAT_RATING_UPDATE', 'RefreshStatsEvent')
    if IS_FOREVER then
        self:RegisterEvent('SKILL_LINES_CHANGED', 'RefreshSkillStats')
        self:RegisterEvent('UNIT_MAXPOWER', 'RefreshStatsEvent')
        self:RegisterEvent('UNIT_DISPLAYPOWER', 'RefreshStatsEvent')
        self:RegisterEvent('UNIT_DAMAGE', 'RefreshStatsEvent')
        self:RegisterEvent('UNIT_RANGEDDAMAGE', 'RefreshStatsEvent')
        -- The pet page.
        self:RegisterEvent('UNIT_PET', 'OnUnitPet')
        self:RegisterEvent('UNIT_PET_EXPERIENCE', 'OnPetStats')
        self:RegisterEvent('PET_STATS_UPDATE', 'OnPetStats')
    end
    self:RegisterEvent('MASTERY_UPDATE', 'RefreshStatsEvent')
    self:RegisterEvent('SPEED_UPDATE', 'RefreshStatsEvent')
    self:RegisterEvent('LIFESTEAL_UPDATE', 'RefreshStatsEvent')
    self:RegisterEvent('AVOIDANCE_UPDATE', 'RefreshStatsEvent')
    self:RegisterEvent('PLAYER_REGEN_ENABLED')
    self:CreateStatsPanel()
    self:CreateConfigButton()
    if _G.CharacterModelScene then
        self:CreateBackgroundSelector()
        self._backgroundSelectorReady = true
    end

    C_Timer.After(0.5, function() self:SafeRefresh() end)

    -- Visibility and initial refresh are handled by our own watcher.  Avoid
    -- hooking CharacterFrame/PaperDollFrame functions because Forever calls
    -- protected TextStatusBar code while opening the character panel.
    self:InstallVisibilityWatcher()

    if KT.db and KT.db.RegisterCallback then
        KT.db.RegisterCallback(self, "OnProfileChanged", "Refresh")
        KT.db.RegisterCallback(self, "OnProfileCopied", "Refresh")
        KT.db.RegisterCallback(self, "OnProfileReset", "Refresh")
    end
end

local function FormatArmoryNumber(value)
    local numeric = SafeArmoryNumber(value)
    if not numeric then
        return "—"
    end

    numeric = math.floor(numeric + 0.5)
    if BreakUpLargeNumbers then
        return BreakUpLargeNumbers(numeric)
    end
    return tostring(numeric)
end

local function SanitizeArmoryTooltip(text, replacement)
    if type(text) ~= "string" then return "" end
    local percentToken = "\001"
    text = text:gsub("%%%%", percentToken)
    text = text:gsub("%%[%d%$%.%-%+]*[cdeEfgGiouXxsq]", tostring(replacement or ""))
    text = text:gsub(percentToken, "%%")
    text = text:gsub("%s+([%.,])", "%1"):gsub("%s%s+", " ")
    return text:gsub("^%s+", ""):gsub("%s+$", "")
end

local function BuildSecondaryStatEntry(displayMode, label, percentValue, ratingValue, color, tooltip, numericValueOverride)
    local safePercent = SafeArmoryNumber(percentValue) or 0
    local safeRating = SafeArmoryNumber(ratingValue)
    local percentText = string.format("%.2f%%", safePercent)
    local safeNumeric = numericValueOverride ~= nil and SafeArmoryNumber(numericValueOverride) or safeRating
    local numericText = safeNumeric and safeNumeric > 0 and FormatArmoryNumber(safeNumeric) or "0"

    local formatMode = "BOTH"
    local kt = _G.LibStub and _G.LibStub("AceAddon-3.0"):GetAddon("KullThranUI", true)
    if kt then
        local ar = kt:GetModule("Armory", true)
        if ar and ar.db and ar.db.profile and ar.db.profile.statFormatMode then
            formatMode = ar.db.profile.statFormatMode
        end
    end

    local displayValue
    if formatMode == "PERCENT" then
        displayValue = percentText
    elseif formatMode == "NUMERIC" then
        displayValue = numericText
    else
        displayValue = string.format("%s (%s)", numericText, percentText)
    end

    return {
        label = label,
        value = displayValue,
        color = color,
        tooltip = tooltip
    }
end

local STAT_LABEL_SETTING_KEYS = {
    strength = "showStrengthLabel",
    agility = "showAgilityLabel",
    intellect = "showIntellectLabel",
    stamina = "showStaminaLabel",
    armor = "showArmorLabel",
    crit = "showCritLabel",
    haste = "showHasteLabel",
    mastery = "showMasteryLabel",
    versatility = "showVersatilityLabel",
    leech = "showLeechLabel",
    avoidance = "showAvoidanceLabel",
    speed = "showSpeedLabel",
    dodge = "showDodgeLabel",
    parry = "showParryLabel",
    block = "showBlockLabel",
}

function AR:IsStatLabelVisible(statKey)
    if not statKey then
        return true
    end

    local settingKey = STAT_LABEL_SETTING_KEYS[statKey]
    if not settingKey then
        return true
    end

    return self.db[settingKey] ~= false
end

function AR:ApplyStatsPanelTheme()
    if not self.StatsFrame then return end

    if KT and KT.ApplyTexturedSurface then
        KT:ApplyTexturedSurface(self.StatsFrame, nil, 0.45)
        if self.StatsFrame.Background then
            self.StatsFrame.Background:SetAlpha(0)
        end
        self.StatsFrame.BackgroundBase:SetAlpha(0)
    else
        self.StatsFrame.BackgroundBase:SetColorTexture(0, 0, 0, 0.96)
        ApplyArmoryPanelTexture(self.StatsFrame.Background)
        LayoutArmoryPanelTexture(self.StatsFrame.Background, self.StatsFrame)
    end

    self.StatsFrame.GradientFill:SetColorTexture(0, 0, 0, 0)
    self.StatsFrame.GradientShade:SetColorTexture(0, 0, 0, 0)
    self.StatsFrame.TopGlow:SetColorTexture(0, 0, 0, 0)
    self.StatsFrame.LeftGlow:SetColorTexture(0, 0, 0, 0)
    self.StatsFrame.BottomLine:SetColorTexture(0, 0, 0, 0)
end

-- ============================================================================
-- CABECERA PERSONALIZADA (HEADER & AURA)
-- ============================================================================
function AR:CreateHeader()
    if self.Header then return end

    -- Marco contenedor
    local h = CreateFrame("Frame", "KT_ArmoryHeader", _G.PaperDollFrame)
    h:SetSize(380, 80)
    h:SetPoint("TOPLEFT", _G.CharacterFrame, "TOPLEFT", 0, 0)
    h:SetFrameStrata("HIGH")
    h:SetFrameLevel(_G.PaperDollFrame:GetFrameLevel() + 10)

    -- 1. ICONO DE CLASE (Siempre visible)
    h.ClassIcon = h:CreateTexture(nil, "OVERLAY", nil, 7)
    h.ClassIcon:SetSize(44, 44)
    h.ClassIcon:SetPoint("TOPLEFT", 8, -8)
    -- Square, framed by UpdateHeader with the style's slot frame.

    -- Marco secundario para Info (Nombre, Nivel, M+)
    local info = CreateFrame("Frame", "KT_ArmoryInfo", _G.PaperDollFrame or _G.CharacterFrame)
    info:SetSize(380, 80)
    info:SetPoint("TOPLEFT", h, "TOPLEFT", 0, 0)
    info:SetFrameStrata("HIGH")
    info:SetFrameLevel(h:GetFrameLevel() + 1)
    h.InfoFrame = info

    -- 2. NOMBRE (En InfoFrame)
    h.Name = info:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    h.Name:SetPoint("TOPLEFT", h.ClassIcon, "TOPRIGHT", 10, -10)
    h.Name:SetJustifyH("LEFT")
    h.Name:SetWordWrap(false)

    -- 3. NIVEL (En InfoFrame)
    h.Level = info:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    h.Level:SetPoint("TOPLEFT", h.Name, "BOTTOMLEFT", 0, -1)

    -- 4. ICONO DE SPEC (En InfoFrame)
    h.SpecIcon = info:CreateTexture(nil, "OVERLAY", nil, 7)
    -- Square, without the round mask; the icon's own border trimmed.
    h.SpecIcon:SetSize(24, 24)
    h.SpecIcon:SetPoint("LEFT", h.Name, "RIGHT", 6, 0)
    h.SpecIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    -- 5. PUNTUACION M+ (En InfoFrame)
    h.Score = info:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    h.Score:SetPoint("TOP", _G.CharacterFrame, "TOP", 0, -34) -- re-centred by UpdateHeader
    h.Score:SetJustifyH("CENTER")

    h.ScoreLabel = info:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    h.ScoreLabel:SetText(LText("M+"))
    h.ScoreLabel:SetTextColor(0.7, 0.7, 0.7)
    h.ScoreLabel:SetPoint("RIGHT", h.Score, "LEFT", -2, 0)
    h.ScoreLabel:SetJustifyH("RIGHT")

    self.Header = h
    self:UpdateHeader()
end

function AR:OpenOptionsPage()
    if KT and KT.OpenRegisteredPage then
        KT:OpenRegisteredPage("armory", true)
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                if KT and KT.OpenRegisteredPage then
                    KT:OpenRegisteredPage("armory", true)
                end
            end)
        end
    elseif KT and KT.OpenMenu then
        KT:OpenMenu("armory")
    end
end

function AR:KUIDebugCheck()
    local missing = {}
    local required = { "UnitStat", "UnitArmor", "GetAverageItemLevel", "GetSpecialization", "GetSpecializationInfo" }
    for i = 1, #required do
        if type(_G[required[i]]) ~= "function" then missing[#missing + 1] = required[i] end
    end
    return {
        dbEnable = self.db and self.db.enable,
        characterFrame = _G.CharacterFrame ~= nil,
        paperDollFrame = _G.PaperDollFrame ~= nil,
        statsFrame = self.StatsFrame ~= nil,
        statsShown = self.StatsFrame and self.StatsFrame:IsShown() or false,
        characterShown = _G.CharacterFrame and _G.CharacterFrame:IsShown() or false,
        paperDollShown = _G.PaperDollFrame and _G.PaperDollFrame:IsShown() or false,
        nativeStatsShown = _G.CharacterStatsPane and _G.CharacterStatsPane:IsShown() or false,
        missingAPIs = (#missing > 0) and table.concat(missing, ",") or nil,
        lastRefreshError = self._lastRefreshError,
        inCombat = InCombatLockdown and InCombatLockdown() or false,
        combatRefreshPending = self._combatRefreshPending == true,
    }
end
function AR:SafeRefresh()
    if InCombatLockdown and InCombatLockdown() then
        self._combatRefreshPending = true
        return false
    end
    local ok, err = pcall(function()
        self:Refresh()
    end)
    if not ok then
        self._lastRefreshError = tostring(err)
        if KT and KT.RecordDebugError then KT:RecordDebugError("Armory", err) end
        if KT and KT.Print then KT:Print(string.format(LText("Armory refresh error: %s"), tostring(err))) end
    else
        self._lastRefreshError = nil
    end
    return ok
end

function AR:PLAYER_REGEN_ENABLED()
    if not self._combatRefreshPending then return end
    self._combatRefreshPending = nil
    C_Timer.After(0.1, function()
        if not self or not self.SafeRefresh then return end
        if InCombatLockdown and InCombatLockdown() then
            self._combatRefreshPending = true
            return
        end
        local characterShown = _G.CharacterFrame and _G.CharacterFrame.IsShown and _G.CharacterFrame:IsShown()
        local paperDollShown = _G.PaperDollFrame and _G.PaperDollFrame.IsShown and _G.PaperDollFrame:IsShown()
        if characterShown or paperDollShown then
            self:SafeRefresh()
        end
    end)
end

function AR:RefreshEquippedItems(_, unit)
    if unit and unit ~= "player" then return end
    self._gearScoreRetries = 0
    if self._equipmentRefreshQueued then return end
    self._equipmentRefreshQueued = true
    C_Timer.After(0.05, function()
        self._equipmentRefreshQueued = nil
        if InCombatLockdown and InCombatLockdown() then
            -- A weapon swapped in combat: Refresh waits for the end of the
            -- fight, but the slots' quality frame and item level, and the
            -- stats, follow the new item now.
            self._combatRefreshPending = true
            local ok, err = pcall(self.UpdateEquippedSlots, self)
            if not ok and KT and KT.RecordDebugError then KT:RecordDebugError("Armory", err) end
            self:QueueCombatStatsUpdate()
            return
        end
        -- Closed: the visibility watcher refreshes everything when it opens. In
        -- combat it does not run, so the slots above are updated even if closed.
        local characterShown = _G.CharacterFrame and _G.CharacterFrame.IsShown and _G.CharacterFrame:IsShown()
        local paperDollShown = _G.PaperDollFrame and _G.PaperDollFrame.IsShown and _G.PaperDollFrame:IsShown()
        if not (characterShown or paperDollShown) then return end
        if self and self.SafeRefresh then self:SafeRefresh() end
    end)
end

function AR:RefreshMovementStats(_, unit)
    if unit and unit ~= 'player' then return end
    local characterShown = _G.CharacterFrame and _G.CharacterFrame.IsShown and _G.CharacterFrame:IsShown()
    local paperDollShown = _G.PaperDollFrame and _G.PaperDollFrame.IsShown and _G.PaperDollFrame:IsShown()
    if not (characterShown or paperDollShown) then return end
    if self._movementRefreshQueued then return end

    self._movementRefreshQueued = true
    C_Timer.After(0.05, function()
        self._movementRefreshQueued = nil
        if self and self.SafeRefresh then
            self:SafeRefresh()
        end
    end)
end

function AR:InstallVisibilityWatcher()
    if self._visibilityWatcher then return end

    local watcher = CreateFrame("Frame")
    local elapsed = 0
    watcher:SetScript("OnUpdate", function(_, delta)
        elapsed = elapsed + (delta or 0)
        if elapsed < 0.1 then return end
        elapsed = 0

        -- Keep the last complete stats snapshot while WoW exposes protected
        -- combat values. Re-layout and visibility work resumes after combat.
        if InCombatLockdown and InCombatLockdown() then
            self._combatRefreshPending = true
            return
        end

        local characterFrame = _G.CharacterFrame
        local paperDollFrame = _G.PaperDollFrame
        local rightPaneCollapsed = characterFrame
            and characterFrame.IsRightPaneCollapsed
            and characterFrame:IsRightPaneCollapsed()
        if characterFrame then
            if not self.Header then self:CreateHeader() end
            if not self.StatsFrame then self:CreateStatsPanel() end
            if self.StatsFrame and not rightPaneCollapsed then
                self:LayoutStatsPanel()
            end
            if not self.configBtn then self:CreateConfigButton() end
            if not self._backgroundSelectorReady and _G.CharacterModelScene then
                self:CreateBackgroundSelector()
                self._backgroundSelectorReady = true
            end
        end
        local nativeStatsPane = _G.CharacterStatsPane
        HideNativeArmoryStats()
        local characterShown = characterFrame and characterFrame.IsShown and characterFrame:IsShown()
        local paperDollShown = paperDollFrame and paperDollFrame.IsShown and paperDollFrame:IsShown()
        local nativeStatsShown = nativeStatsPane and nativeStatsPane.IsShown and nativeStatsPane:IsShown()
        -- Forever puede dejar CharacterFrame oculto mientras PaperDollFrame sigue visible.
        -- PaperDollFrame es la fuente fiable para decidir si mostrar nuestras estadisticas.
        local shouldShow = paperDollShown
            and not rightPaneCollapsed
            and self._ktExternalPaneController ~= true

        -- Keep Blizzard's replaced stats pane hidden without hooking its Show
        -- method. This avoids entering the protected CharacterFrame path.
        if nativeStatsShown then
            nativeStatsPane:Hide()
        end

        if shouldShow then
            if _G.CharacterFrame and _G.CharacterFrame.TitleText and _G.CharacterFrame.TitleText:IsShown() then
                _G.CharacterFrame.TitleText:Hide()
            end
            if _G.CharacterLevelText and _G.CharacterLevelText:IsShown() then
                _G.CharacterLevelText:Hide()
            end
            if not self.db.showPortrait and _G.CharacterFramePortrait and _G.CharacterFramePortrait:IsShown() then
                _G.CharacterFramePortrait:Hide()
            end
            if self.StatsFrame and not self.StatsFrame:IsShown() then
                self.StatsFrame:Show()
            end
            if not self._armoryWasVisible then
                self._armoryWasVisible = true
                self:UpdateBackground()
                if not self:SafeRefresh() and InCombatLockdown and InCombatLockdown() then
                    -- Opened in combat after a swap: the slots still show it.
                    pcall(self.UpdateEquippedSlots, self)
                end
            end
        elseif self._ktExternalPaneController ~= true then
            self._armoryWasVisible = nil
            if self.StatsFrame and self.StatsFrame:IsShown() then
                self.StatsFrame:Hide()
            end
        end
    end)

    self._visibilityWatcher = watcher
end

-- In combat, and in battlegrounds even out of combat, Forever turns attributes,
-- attack and defence into secret values, so CollectStats leaves those rows (and
-- their now empty sections) out. The panel keeps the last list read with every
-- value readable and shows its value for every row that is hidden now; rows
-- still readable (health, mana, resistances) stay live. A hidden row whose
-- current value the client still gives as secret text (armor, so Sunder Armor
-- shows) displays that text over the old value, which its tooltip then names.
function AR:CollectStatsForDisplay()
    local isPet = self.statsUnit == "pet"
    local current, complete, liveTexts = self:CollectCompleteStats(self.statsUnit)
    if complete then
        if isPet then self._lastCompletePetStats = current else self._lastCompleteStats = current end
        return current
    end
    if InCombatLockdown and InCombatLockdown() then self._combatRefreshPending = true end
    local last
    if isPet then last = self._lastCompletePetStats else last = self._lastCompleteStats end
    if not last then return current end
    local live = {}
    for _, data in ipairs(current) do
        if data.statKey then live[data.statKey] = data end
    end
    local merged = {}
    for _, data in ipairs(last) do
        local row = data.statKey and live[data.statKey]
        local liveText = not row and data.statKey and liveTexts and liveTexts[data.statKey]
        if liveText then
            -- A copy: the stored list keeps its own rows for the next merge.
            row = {}
            for key, value in pairs(data) do row[key] = value end
            row.liveValue, row.hasLiveValue = liveText.text, true
            row.outOfCombatValue = data.numericValue or data.value
            -- What the old value said about auras may no longer hold.
            row.valueColor, row.armorReduction, row.armorUnreduced = nil, nil, nil
        end
        merged[#merged + 1] = row or data
    end
    return merged
end

-- The stats list, whether every value in it could be read (false in combat or
-- when any row came back secret: a battleground out of combat), and the secret
-- texts of the rows left out, by stat key ({ text = ... }).
function AR:CollectCompleteStats(unit)
    self._statsSecretSeen = nil
    self._liveStatTexts = {}
    local list = self:CollectStats(unit)
    local complete = not self._statsSecretSeen and not (InCombatLockdown and InCombatLockdown())
    local liveTexts = self._liveStatTexts
    self._statsSecretSeen, self._liveStatTexts = nil, nil
    return list, complete, liveTexts
end

-- Keeps that out-of-combat list current while the panel is closed, so opening
-- it for the first time in combat still has every stat. At most once a second.
function AR:QueueStatsSnapshot()
    if self._statsSnapshotQueued then return end
    self._statsSnapshotQueued = true
    C_Timer.After(1, function()
        self._statsSnapshotQueued = nil
        if InCombatLockdown and InCombatLockdown() then return end
        -- An open panel refreshes the list itself through UpdateMyStats.
        if self.StatsFrame and self.StatsFrame:IsShown() then return end
        if not self.db then return end
        -- A list with secret rows (battleground) would replace the full one.
        local ok, list, complete = pcall(self.CollectCompleteStats, self)
        if ok and complete and type(list) == "table" then self._lastCompleteStats = list end
        if IS_FOREVER and HasPetUI and HasPetUI() then
            ok, list, complete = pcall(self.CollectCompleteStats, self, "pet")
            if ok and complete and type(list) == "table" then self._lastCompletePetStats = list end
        end
    end)
end

-- Skill gains (the Defense row); the event's payload is not a unit.
function AR:RefreshSkillStats()
    self:RefreshStatsEvent()
end

-- Whose stats the panel shows: "pet" on Forever's pet page, else the player's.
function AR:SetStatsUnit(unit)
    if (self.statsUnit or "player") == unit then return end
    self.statsUnit = unit
    if self.Header then self:UpdateHeader() end
    -- A hidden panel is rebuilt when it shows.
    self:UpdateMyStats()
    local scroll = self.StatsFrame and self.StatsFrame.ScrollFrame
    if scroll then scroll:SetVerticalScroll(0) end
end

function AR:OnPetStats()
    if self.statsUnit == "pet" then self:RefreshStatsEvent(nil, "pet") end
end

function AR:OnUnitPet(_, unit)
    if unit ~= "player" then return end
    self._lastCompletePetStats = nil
    self:OnPetStats()
end

-- In combat Refresh waits for the end of the fight, but an open stats panel
-- still redraws its rows (the live ones, and armor's secret text) at most
-- four times a second.
function AR:QueueCombatStatsUpdate()
    if self._combatStatsQueued then return end
    if not (self.StatsFrame and self.StatsFrame:IsShown()) then return end
    self._combatStatsQueued = true
    C_Timer.After(0.25, function()
        self._combatStatsQueued = nil
        if not (self.StatsFrame and self.StatsFrame:IsShown()) then return end
        local ok, err = pcall(self.UpdateMyStats, self)
        if not ok and KT and KT.RecordDebugError then KT:RecordDebugError("Armory", err) end
    end)
end

function AR:RefreshStatsEvent(_, unit)
    if unit and unit ~= "player" and not (unit == "pet" and self.statsUnit == "pet") then return end
    if InCombatLockdown and InCombatLockdown() then
        self._combatRefreshPending = true
        self:QueueCombatStatsUpdate()
        return
    end
    self:QueueStatsSnapshot()
    if self._statsRefreshQueued then return end

    self._statsRefreshQueued = true
    C_Timer.After(0.05, function()
        self._statsRefreshQueued = nil
        if self and self.SafeRefresh then
            self:SafeRefresh()
        end
    end)
end

-- Choosing another title arrives as a name update of the player.
function AR:OnUnitNameUpdate(_, unit)
    if unit == "player" then self:UpdateHeader() end
end

function AR:UpdateHeader()
    if not self.Header then return end
    local LSM = LibStub("LibSharedMedia-3.0", true)

    -- A. AURA (CLASE)
    local _, class = UnitClass("player")
    if class and ns.ArmoryStatStyle then
        -- Square class icon framed with the style's slot frame.
        ns.ArmoryStatStyle:ClassIcon(self.Header.InfoFrame, self.Header.ClassIcon, class, ns.ArmoryStyles:Get(self:GetStyleKey()).slotFrame)
        self.Header.ClassIcon:SetAlpha(1)
        self.Header.ClassIcon:Show()
    end

    -- B. NOMBRE Y CLASE TEXTO
    -- Forever has no M+ score next to the name: room for the title too.
    local name = (IS_FOREVER and UnitPVPName and UnitPVPName("player")) or UnitName("player")
    local classColor = C_ClassColor.GetClassColor(class)

    local nameFont = SafeFont(self.db.charNameFont, STANDARD_TEXT_FONT)
    self.Header.Name:SetFont(nameFont, self.db.charNameSize or 16, self.db.charNameOutline or "OUTLINE")
    self.Header.Name:SetWidth(0)
    self.Header.Name:SetText(name)
    if self.Header.Name:GetStringWidth() > ARMORY_HEADER_NAME_MAX_WIDTH then
        self.Header.Name:SetWidth(ARMORY_HEADER_NAME_MAX_WIDTH)
    end
    if classColor then
        self.Header.Name:SetTextColor(classColor.r, classColor.g, classColor.b)
    else
        self.Header.Name:SetTextColor(1, 1, 1)
    end

    -- C. NIVEL
    local levelFont = (self.db.charLevelFont and SafeFont(self.db.charLevelFont, "GameFontHighlight")) or "GameFontHighlight"
    self.Header.Level:SetFont(levelFont, self.db.charLevelSize or 12, self.db.charLevelOutline or "OUTLINE")
    local level = UnitLevel("player")
    local petLevel = _G.PetCharacterLevelText
    if petLevel and self.statsUnit == "pet" then
        -- The client's own line for the pet (level, family and loyalty).
        petLevel:Hide()
        self.Header.Level:SetText(petLevel:GetText() or "")
    else
        self.Header.Level:SetText(string.format(LText("Level %s"), tostring(level)))
    end

    -- D. ICONO SPEC
    -- Forever has one specialization per class, with the class's own icon: it
    -- would repeat the class icon, so it only shows when the portrait hides it.
    local repeatsClassIcon = IS_FOREVER and not self.db.showPortrait
    local currentSpec = not repeatsClassIcon and GetSpecialization() or nil
    if currentSpec then
        local _, _, _, icon = GetSpecializationInfo(currentSpec)
        if icon then
            self.Header.SpecIcon:SetTexture(icon)
            self.Header.SpecIcon:SetAlpha(1)
            self.Header.SpecIcon:Show()
        end
    else
        self.Header.SpecIcon:Hide()
    end

    -- E. SCORE (M+ / PVP)
    local scoreType = self.db.scoreType or "M+"
    local score = 0
    local labelText = LText("M+")
    local color = {r=1, g=1, b=1}

    if scoreType == "M+" then
        score = C_ChallengeMode.GetOverallDungeonScore()
        labelText = LText("M+")
        color = C_ChallengeMode.GetDungeonScoreRarityColor(score) or {r=1, g=1, b=1}
    elseif scoreType == "PVP" then
        labelText = "PvP"
        local maxRating = 0

        -- Check 2v2, 3v3, RBG
        for _, bracket in pairs({1, 2, 4}) do
            local rating = select(1, GetPersonalRatedInfo(bracket))
            if rating and rating > maxRating then maxRating = rating end
        end

        -- Check Solo Shuffle
        if C_PvP and C_PvP.GetSoloShufflePersonalRatedInfo then
            local shuffleRating = C_PvP.GetSoloShufflePersonalRatedInfo()
            if shuffleRating and shuffleRating > maxRating then maxRating = shuffleRating end
        end

        score = maxRating

        -- Colors based on rating thresholds
        if score >= 2400 then color = {r=1, g=0.5, b=0} -- Elite
        elseif score >= 2100 then color = {r=0.6, g=0.2, b=0.8} -- Duelist
        elseif score >= 1800 then color = {r=0, g=0.44, b=0.87} -- Rival
        elseif score >= 1600 then color = {r=0, g=0.8, b=0} -- Challenger
        elseif score >= 1400 then color = {r=0.8, g=0.8, b=0} -- Combatant
        else color = {r=0.5, g=0.5, b=0.5} end
    end

    local scoreFont = SafeFont(self.db.scoreFont, STANDARD_TEXT_FONT)
    local scoreSize = self.db.scoreSize or 22
    local scoreOutline = self.db.scoreOutline or "OUTLINE"

    self.Header.Score:SetFont(scoreFont, scoreSize, scoreOutline)
    self.Header.ScoreLabel:SetFont(scoreFont, scoreSize, scoreOutline)
    self.Header.ScoreLabel:SetText(labelText)

    if score and score > 0 then
        self.Header.Score:SetText(score)
        self.Header.Score:SetTextColor(color.r, color.g, color.b)
        self.Header.ScoreLabel:Show()
    else
        self.Header.Score:SetText("")
        self.Header.ScoreLabel:Hide()
    end

    -- Score (label + value) centred on the window, a little under the top bar.
    local labelWidth = self.Header.ScoreLabel:IsShown() and ((self.Header.ScoreLabel:GetStringWidth() or 0) + 2) or 0
    self.Header.Score:ClearAllPoints()
    self.Header.Score:SetPoint("TOP", _G.CharacterFrame, "TOP", labelWidth / 2, -34)

    if self.db.showPortrait and _G.CharacterFramePortrait then
        SetPortraitTexture(_G.CharacterFramePortrait, "player")
    end
end

-- ============================================================================
-- BACKGROUND SELECTOR
-- ============================================================================

function AR:CreateBackgroundSelector()
    local modelScene = _G.CharacterModelScene
    if modelScene and not modelScene.KT_Armory_BG then
        modelScene.KT_Armory_BG = modelScene:CreateTexture(nil, "ARTWORK")
        modelScene.KT_Armory_BG:SetDrawLayer("ARTWORK", -8)
        modelScene.KT_Armory_BG:SetAllPoints(modelScene)

        if modelScene.BackgroundOverlay then modelScene.BackgroundOverlay:SetAlpha(0) end

    end

    if modelScene then
        local btn = CreateFrame("Button", "KT_ArmoryBGSelector", modelScene)
        btn:SetSize(20, 20)
        if _G.CharacterTabardSlot then
            btn:SetPoint("LEFT", _G.CharacterTabardSlot, "RIGHT", 6, 0)
        else
            btn:SetPoint("TOPRIGHT", modelScene, "TOPRIGHT", -5, -5)
        end
        btn:SetNormalTexture("Interface\\Icons\\INV_Misc_Map02")
        btn:GetNormalTexture():SetTexCoord(0.1, 0.9, 0.1, 0.9)
        btn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")

        btn:SetScript("OnClick", function(self)
            if not MenuUtil then return end
            MenuUtil.CreateContextMenu(self, function(owner, root)
                root:CreateTitle(LText("Select Background"))
                for _, data in ipairs(BACKGROUND_LIST) do
                    root:CreateCheckbox(LText(data.name),
                        function() return AR.db.backgroundType == data.key end,
                        function() AR.db.backgroundType = data.key; AR:UpdateBackground() end
                    )
                end
            end)
        end)
        self:PlaceBackgroundButton()
    end
end

-- In the header, right above the arrow that folds the right panel, with the
-- style's own icon. Returns false until the stats panel exists to anchor it.
function AR:PlaceBackgroundButton()
    local btn, stats = _G.KT_ArmoryBGSelector, self.StatsFrame
    if not (btn and stats) then return false end
    local normal = btn:GetNormalTexture()
    if normal and self.StatStyle then
        self.StatStyle:SetGlyph(normal, self.Styles:Get(self:GetStyleKey()).stats, "background")
    end
    if not btn._ktTooltip then
        btn._ktTooltip = true
        btn:HookScript("OnEnter", function(button)
            GameTooltip:SetOwner(button, "ANCHOR_BOTTOM")
            GameTooltip:SetText(LText("Select Background"))
            GameTooltip:Show()
        end)
        btn:HookScript("OnLeave", function() GameTooltip:Hide() end)
    end
    btn:SetParent(_G.PaperDollFrame or stats:GetParent())
    btn:SetSize(18, 18)
    btn:SetFrameStrata("HIGH")
    btn:ClearAllPoints()
    btn:SetPoint("TOPRIGHT", stats, "TOPLEFT", -7, -5)
    return true
end

function AR:UpdateBackground()
    local modelScene = _G.CharacterModelScene
    local bg = modelScene and modelScene.KT_Armory_BG
    local type = self.db.backgroundType or "CLASS"
    local filename = nil

    if type == "CLASS" then
        local _, classFilename = UnitClass("player")
        filename = CLASS_BACKGROUND_FILES[classFilename]
    else
        for _, d in ipairs(BACKGROUND_LIST) do
            if d.key == type then filename = d.file break end
        end
    end

    filename = filename or DEFAULT_BACKGROUND_FILE

    if bg then
        bg:SetTexture(TEXTURE_PATH .. filename)
        bg:SetTexCoord(0, 1, 0, 1)
        bg:SetVertexColor(1, 1, 1, 1)
        bg:Show()
        if modelScene.BackgroundOverlay then modelScene.BackgroundOverlay:SetAlpha(0) end
    end
end

function AR:PLAYER_ENTERING_WORLD()
    self:Refresh()
    self:QueueStatsSnapshot()
end

-- ============================================================================
-- SLOTS UPDATE
-- ============================================================================

local function CreateSlotQualityBorder(button)
    local border = CreateFrame("Frame", nil, button)
    border:SetAllPoints(button)
    border:SetFrameLevel(button:GetFrameLevel() + 8)
    border:EnableMouse(false)
    border.edges = {}

    for index = 1, 4 do
        border.edges[index] = border:CreateTexture(nil, "OVERLAY", nil, 7)
    end

    border.edges[1]:SetPoint("TOPLEFT")
    border.edges[1]:SetPoint("TOPRIGHT")
    border.edges[1]:SetHeight(2)
    border.edges[2]:SetPoint("BOTTOMLEFT")
    border.edges[2]:SetPoint("BOTTOMRIGHT")
    border.edges[2]:SetHeight(2)
    border.edges[3]:SetPoint("TOPLEFT")
    border.edges[3]:SetPoint("BOTTOMLEFT")
    border.edges[3]:SetWidth(2)
    border.edges[4]:SetPoint("TOPRIGHT")
    border.edges[4]:SetPoint("BOTTOMRIGHT")
    border.edges[4]:SetWidth(2)

    -- Styled frame (ArmoryStyles slotFrame): metal art plus a white layer
    -- tinted with the item quality.
    border.frame = border:CreateTexture(nil, "OVERLAY", nil, 6)
    border.tint = border:CreateTexture(nil, "OVERLAY", nil, 7)
    border.tint:SetBlendMode("BLEND")

    button.ktQualityBorder = border
    return border
end

local function SetSlotBackdropEdge(button, alpha)
    if button.backdrop and button.backdrop.SetBackdropBorderColor then
        button.backdrop:SetBackdropBorderColor(0, 0, 0, alpha)
    end
end

local function GetSlotFrameStyle()
    local styles = ns and ns.ArmoryStyles
    local styleKey = AR:GetStyleKey()
    return styles and styles:Get(styleKey).slotFrame or nil, styleKey
end

-- The styled frame stays on empty slots and uncached items; the tint only
-- shows from slotFrame.minTintQuality up, at the profile's strength for this
-- style or the style's default.
local function ShowStyledSlotFrame(button, slotFrame, quality, styleKey)
    local border = button.ktQualityBorder or CreateSlotQualityBorder(button)
    local target = button.backdrop or button
    -- Size from the slot button: the skin backdrop is anchored by two points
    -- and can report 0x0 before its rect resolves.
    local width, height = button:GetSize()
    border:ClearAllPoints()
    border:SetAllPoints(target)
    for index = 1, 4 do
        border.edges[index]:Hide()
    end
    for _, layer in ipairs({ border.frame, border.tint }) do
        layer:ClearAllPoints()
        layer:SetPoint("CENTER", target, "CENTER")
        layer:SetSize(width * slotFrame.scale, height * slotFrame.scale)
    end
    border.frame:SetTexture(slotFrame.frame)
    border.frame:Show()

    local options = (AR.db and AR.db.slotFrame) or {}
    if quality and quality >= slotFrame.minTintQuality and options.tintByQuality ~= false then
        local r, g, b = C_Item.GetItemQualityColor(quality)
        border.tint:SetTexture(slotFrame.tint)
        border.tint:SetVertexColor(r, g, b)
        local strength = type(options.strength) == "table" and options.strength[styleKey]
        border.tint:SetAlpha(strength or slotFrame.tintStrength)
        border.tint:Show()
    else
        border.tint:Hide()
    end
    SetSlotBackdropEdge(button, 0)
    border:Show()
end

local function UpdateSlotQualityBorder(button, slotID, itemLink)
    local quality
    if itemLink then
        quality = GetInventoryItemQuality and GetInventoryItemQuality("player", slotID)
        if quality == nil and C_Item.GetItemQualityByID then
            quality = C_Item.GetItemQualityByID(itemLink)
        end
        if quality == nil then
            local _, _, cachedQuality = GetItemInfo(itemLink)
            quality = cachedQuality
        end
    end

    local slotFrame, styleKey = GetSlotFrameStyle()
    if slotFrame then
        ShowStyledSlotFrame(button, slotFrame, quality, styleKey)
        return quality
    end

    local border = button.ktQualityBorder
    if border then
        border.frame:Hide()
        border.tint:Hide()
    end
    SetSlotBackdropEdge(button, 1)
    if quality == nil then
        if border then
            border:Hide()
        end
        return nil
    end

    local r, g, b = C_Item.GetItemQualityColor(quality)
    border = border or CreateSlotQualityBorder(button)
    border:ClearAllPoints()
    border:SetAllPoints(button.backdrop or button)
    for index = 1, 4 do
        border.edges[index]:SetColorTexture(r, g, b, 1)
        border.edges[index]:Show()
    end
    border:Show()

    return quality
end

-- With an enchant or poison waiting for a target, the client shades the slots
-- it cannot go on (ItemContextOverlay, a texture on the slot button). The
-- styled frame, its quality tint and the item level text draw above that
-- shade, so they fade with it.
local SLOT_CONTEXT_DIM_ALPHA = 0.2

local function SyncSlotContextDim(button)
    local overlay = button.ItemContextOverlay
    local alpha = (overlay and overlay:IsShown()) and SLOT_CONTEXT_DIM_ALPHA or 1
    if button.ktQualityBorder then button.ktQualityBorder:SetAlpha(alpha) end
    if button.ktIlvl then button.ktIlvl:SetAlpha(alpha) end
    if button.ktEnchant then button.ktEnchant:SetAlpha(alpha) end
end

local function HookSlotContextDim(button)
    if button.ktContextDimHooked or type(button.UpdateItemContextOverlay) ~= "function" then return end
    button.ktContextDimHooked = true
    hooksecurefunc(button, "UpdateItemContextOverlay", SyncSlotContextDim)
end

-- Draws the current style's slot frame on any slot-sized frame (the options
-- live preview uses it). Returns false, hiding what it drew, when the style
-- has no styled frame so the caller keeps its own border.
function AR:DrawSlotFrame(slot, quality)
    local slotFrame, styleKey = GetSlotFrameStyle()
    if slotFrame then
        ShowStyledSlotFrame(slot, slotFrame, quality, styleKey)
        return true
    end
    if slot.ktQualityBorder then
        slot.ktQualityBorder.frame:Hide()
        slot.ktQualityBorder.tint:Hide()
        slot.ktQualityBorder:Hide()
    end
    return false
end

function AR:UpdateSlot(button)
    -- Skip hidden character-frame refreshes. The enchant tooltip scan is
    -- expensive and the overlays are refreshed again when the panel opens.
    local characterShown = _G.CharacterFrame and _G.CharacterFrame.IsShown and _G.CharacterFrame:IsShown()
    local paperDollShown = _G.PaperDollFrame and _G.PaperDollFrame.IsShown and _G.PaperDollFrame:IsShown()
    if not (characterShown or paperDollShown) then return end

    local slotID = button:GetID()
    local isEquipSlot = false
    for _, id in pairs(SLOT_IDS) do if id == slotID then isEquipSlot = true break end end
    if not isEquipSlot then return end

    if not button.ktIlvl then
        button.ktIlvl = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
        button.ktIlvl:SetPoint("TOPLEFT", 2, -2)
    end
    if not button.ktEnchant then
        button.ktEnchant = button:CreateFontString(nil, "OVERLAY", "SystemFont_Tiny")
    end

    button.ktEnchant:ClearAllPoints()
    local isRight = (slotID == 6 or slotID == 7 or slotID == 8 or slotID == 10 or slotID == 11 or slotID == 12 or slotID == 13 or slotID == 14 or slotID == 16)

    if isRight then
        button.ktEnchant:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", (self.db.enchantX or 0), (self.db.enchantY or 2))
        button.ktEnchant:SetJustifyH("RIGHT")
    else
        button.ktEnchant:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", (self.db.enchantX or 0), (self.db.enchantY or 2))
        button.ktEnchant:SetJustifyH("LEFT")
    end

    local link = GetInventoryItemLink("player", slotID)
    local quality = UpdateSlotQualityBorder(button, slotID, link)
    HookSlotContextDim(button)
    SyncSlotContextDim(button)
    if not link then
        button.ktIlvl:SetText(""); button.ktEnchant:SetText("");
        button.ktIlvl:Hide(); button.ktEnchant:Hide();
        return
    end

    -- 1. ITEM LEVEL
    if self.db.showIlvl then
        local effectiveILvl = 0
        local itemLoc = ItemLocation:CreateFromEquipmentSlot(slotID)

        if C_Item.DoesItemExist(itemLoc) then
            effectiveILvl = C_Item.GetCurrentItemLevel(itemLoc)
        end

        if not effectiveILvl or effectiveILvl == 0 then effectiveILvl = C_Item.GetDetailedItemLevelInfo(link) end

        local LSM = LibStub("LibSharedMedia-3.0", true)
        local font = STANDARD_TEXT_FONT
        if self.db.ilvlFont then font = SafeFont(self.db.ilvlFont, STANDARD_TEXT_FONT) end
        button.ktIlvl:SetFont(font, self.db.ilvlSize or 12, self.db.ilvlOutline or "OUTLINE")
        button.ktIlvl:SetText(effectiveILvl or "")
        button.ktIlvl:Show()

        if self.db.ilvlColorByRarity and quality then
            local r, g, b = C_Item.GetItemQualityColor(quality)
            button.ktIlvl:SetTextColor(r, g, b)
        else
            local c = self.db.ilvlColor
            button.ktIlvl:SetTextColor(c.r, c.g, c.b)
        end
    else
        button.ktIlvl:Hide()
    end

    -- 2. ENCHANTS
    if self.db.showEnchant then
        local enchantText, enchantIcon = self:GetEnchantText(link)
        local LSM = LibStub("LibSharedMedia-3.0", true)
        local font = STANDARD_TEXT_FONT
        if self.db.enchantFont then font = SafeFont(self.db.enchantFont, STANDARD_TEXT_FONT) end

        button.ktEnchant:SetFont(font, self.db.enchantSize or 10, "OUTLINE")
        if enchantText then
            if string.len(enchantText) > 18 then enchantText = string.sub(enchantText, 1, 15).."..." end
            if enchantIcon then
                enchantText = enchantText.." "..enchantIcon
            end
            button.ktEnchant:SetText(enchantText)
            local c = self.db.enchantColor
            button.ktEnchant:SetTextColor(c.r, c.g, c.b)
            -- ArmoryProgressBridge draws the enchant beside the slot (ktEnchantDetail) and hides
            -- this one; a later refresh here must not show it again on top.
            button.ktEnchant:SetShown(not button.ktEnchantDetail)
        else
            button.ktEnchant:Hide()
        end
    else
        button.ktEnchant:Hide()
    end
end

-- Every equipment slot's overlays (UpdateSlot skips them while the panel is
-- closed). They only touch KUI's own textures and texts, so they also run in combat.
function AR:UpdateEquippedSlots()
    for slotName in pairs(SLOT_IDS) do
        local button = _G["Character" .. slotName]
        if button then self:UpdateSlot(button) end
    end
end

function AR:GetEnchantText(itemLink)
    if not itemLink then return nil end
    local enchantID = tonumber(string.match(itemLink, "item:%d+:(%d+):"))
    if not enchantID or enchantID == 0 then return nil end

    local data = C_TooltipInfo.GetHyperlink(itemLink)
    if (issecretvalue and issecretvalue(data))
        or (canaccessvalue and not canaccessvalue(data))
        or type(data) ~= "table" then return nil end
    local lines = data.lines
    if (issecretvalue and issecretvalue(lines))
        or (canaccessvalue and not canaccessvalue(lines))
        or type(lines) ~= "table" then return nil end

    local pattern = _G.ENCHANTED_TOOLTIP_LINE:gsub("([%(%)%.%%%+%-%*%?%[%^%$])", "%%%1")
    pattern = pattern:gsub("%%%%s", "(.+)")

    for _, line in ipairs(lines) do
        local lineAccessible = not (issecretvalue and issecretvalue(line))
            and (not canaccessvalue or canaccessvalue(line))
        local text = lineAccessible and type(line) == "table" and line.leftText or nil
        if text and not (issecretvalue and issecretvalue(text))
            and (not canaccessvalue or canaccessvalue(text)) then
            local icon = text:match(ENCHANT_QUALITY_ICON_PATTERN)
            local cleanText = text
                :gsub("|c%x%x%x%x%x%x%x%x", "")
                :gsub("|r", "")
                :gsub("|T.-|t", "")
                :gsub(ENCHANT_QUALITY_ICON_PATTERN, "")
            local enchant = cleanText:match(pattern)
            if enchant then
                enchant = enchant:gsub("^%s+", ""):gsub("%s+$", "")
                return enchant, icon
            end
        end
    end
    return nil
end

-- ============================================================================
-- STATS PANEL
-- ============================================================================

local STAT_ICON_PATH = "Interface" .. string.char(92) .. "Icons" .. string.char(92)

local function StaticIcon(texture)
    if not texture then return "" end
    return string.format("|T%s:14:14:0:0:64:64:5:59:5:59|t ", texture)
end

-- Use stable texture paths instead of spell lookups. Several Forever stat
-- spell IDs are unavailable or map to unrelated icons, which caused missing
-- and repeated icons in the custom panel.
local ICONS = {
    -- Secondary
    Crit = StaticIcon(STAT_ICON_PATH .. "ability_hunter_mongoosebite"),
    Haste = StaticIcon(STAT_ICON_PATH .. "spell_nature_giftofthewild"),
    Mastery = StaticIcon(STAT_ICON_PATH .. "spell_arcane_prismaticcloak"),
    Versatility = StaticIcon(STAT_ICON_PATH .. "spell_holy_powerinfusion"),

    -- Forever's own rows
    MoveSpeed = StaticIcon(STAT_ICON_PATH .. "inv_boots_05"),
    MainHand = StaticIcon(STAT_ICON_PATH .. "inv_sword_04"),
    OffHand = StaticIcon(STAT_ICON_PATH .. "inv_weapon_shortblade_05"),
    Ranged = StaticIcon(STAT_ICON_PATH .. "inv_weapon_bow_07"),
    RangedPower = StaticIcon(STAT_ICON_PATH .. "ability_trueshot"),
    Hit = StaticIcon(STAT_ICON_PATH .. "ability_marksmanship"),
    Expertise = StaticIcon(STAT_ICON_PATH .. "ability_dualwield"),
    ArmorPen = StaticIcon(STAT_ICON_PATH .. "ability_warrior_sunder"),
    SpellHealing = StaticIcon(STAT_ICON_PATH .. "spell_holy_flashheal"),
    SpellPen = StaticIcon(STAT_ICON_PATH .. "spell_arcane_starfire"),

    -- Attributes
    Strength = StaticIcon(STAT_ICON_PATH .. "inv_sword_07"),
    Agility = StaticIcon(STAT_ICON_PATH .. "ability_hunter_aspectofthemonkey"),
    Intellect = StaticIcon(STAT_ICON_PATH .. "spell_holy_magicalsentry"),
    Stamina = StaticIcon(STAT_ICON_PATH .. "inv_misc_coin_01"),
    Spirit = StaticIcon(STAT_ICON_PATH .. "spell_holy_divinespirit"),
    Health = StaticIcon(STAT_ICON_PATH .. "spell_holy_wordfortitude"),
    Mana = StaticIcon(STAT_ICON_PATH .. "spell_shadow_manaburn"),
    GCD = StaticIcon(STAT_ICON_PATH .. "inv_misc_pocketwatch_01"),

    -- Attack
    AttackPower = StaticIcon(STAT_ICON_PATH .. "ability_warrior_bloodbath"),
    AttackSpeed = StaticIcon(STAT_ICON_PATH .. "ability_rogue_sprint"),
    SpellPower = StaticIcon(STAT_ICON_PATH .. "spell_fire_fireball"),

    -- Defense
    Defense = StaticIcon(STAT_ICON_PATH .. "ability_warrior_defensivestance"),
    Armor = StaticIcon(STAT_ICON_PATH .. "inv_chest_plate06"),
    Dodge = StaticIcon(STAT_ICON_PATH .. "ability_rogue_quickrecovery"),
    Parry = StaticIcon(STAT_ICON_PATH .. "ability_parry"),
    Block = StaticIcon(STAT_ICON_PATH .. "inv_shield_1h_alliance_d_02"),

    -- Resistances
    Arcane = StaticIcon(STAT_ICON_PATH .. "spell_arcane_arcane01"),
    Fire = StaticIcon(STAT_ICON_PATH .. "spell_fire_fire"),
    Frost = StaticIcon(STAT_ICON_PATH .. "spell_frost_frostshock"),
    Nature = StaticIcon(STAT_ICON_PATH .. "spell_nature_natureguardian"),
    Shadow = StaticIcon(STAT_ICON_PATH .. "spell_shadow_shadowbolt"),

    -- General
    Leech = StaticIcon(STAT_ICON_PATH .. "ability_hunter_mendpet"),
    Avoidance = StaticIcon(STAT_ICON_PATH .. "spell_nature_stoneskin"),
    Speed = StaticIcon(STAT_ICON_PATH .. "ability_rogue_sprint"),
}

-- Glyph of the style icon atlases (ArmoryStyles) for each stat, found by the
-- texture the stat label already carries, so the rows need no extra field.
-- Earlier entries win when two stats share a texture (AttackSpeed, Speed).
local STAT_GLYPHS = {
    { "Crit", "crit" }, { "Haste", "haste" }, { "Mastery", "mastery" }, { "Versatility", "versatility" },
    { "Strength", "strength" }, { "Agility", "agility" }, { "Intellect", "intellect" }, { "Stamina", "stamina" },
    { "Spirit", "spirit" }, { "Health", "health" }, { "Mana", "mana" }, { "GCD", "haste" },
    { "AttackPower", "attack_power" }, { "AttackSpeed", "attack_speed" }, { "SpellPower", "spell_power" },
    { "Armor", "armor" }, { "Dodge", "dodge" }, { "Parry", "parry" }, { "Block", "block" },
    { "Leech", "leech" }, { "Avoidance", "avoidance" }, { "Speed", "speed" },
    { "Arcane", "arcane" }, { "Fire", "fire" }, { "Frost", "frost" }, { "Nature", "nature" }, { "Shadow", "shadow" },
    -- Forever's own stats use glyphs of Retail stats its panel does not have.
    { "Hit", "avoidance" }, { "Expertise", "mastery" }, { "ArmorPen", "armor" }, { "MoveSpeed", "speed" },
    { "MainHand", "attack_power" }, { "OffHand", "attack_power" }, { "Ranged", "crit" }, { "RangedPower", "crit" },
    { "SpellHealing", "leech" }, { "SpellPen", "versatility" }, { "Defense", "pvp" },
}
local STAT_GLYPH_BY_TEXTURE = {}
for _, entry in ipairs(STAT_GLYPHS) do
    local icon = ICONS[entry[1]]
    local texture = type(icon) == "string" and icon:match("|T([^:]+)")
    if texture and not STAT_GLYPH_BY_TEXTURE[texture] then
        STAT_GLYPH_BY_TEXTURE[texture] = entry[2]
    end
end

local function ArmoryStatGlyph(label)
    local texture = type(label) == "string" and label:match("^|T([^:]+)")
    return texture and STAT_GLYPH_BY_TEXTURE[texture] or nil
end

local function BuildSecondaryStatEntry(displayMode, label, percentValue, ratingValue, color, tooltip, numericValueOverride)
    local safePercent = SafeArmoryNumber(percentValue) or 0
    local safeRating = SafeArmoryNumber(ratingValue)
    local percentText = string.format("%.2f%%", safePercent)
    local safeNumeric = numericValueOverride ~= nil and SafeArmoryNumber(numericValueOverride) or safeRating
    local numericText = safeNumeric and safeNumeric > 0 and FormatArmoryNumber(safeNumeric) or "0"

    local formatMode = "BOTH"
    local kt = _G.LibStub and _G.LibStub("AceAddon-3.0"):GetAddon("KullThranUI", true)
    if kt then
        local ar = kt:GetModule("Armory", true)
        if ar and ar.db and ar.db.profile and ar.db.profile.statFormatMode then
            formatMode = ar.db.profile.statFormatMode
        end
    end

    local displayValue
    if formatMode == "PERCENT" then
        displayValue = percentText
    elseif formatMode == "NUMERIC" then
        displayValue = numericText
    else
        displayValue = string.format("%s (%s)", numericText, percentText)
    end

    return {
        label = label,
        value = displayValue,
        color = color,
        tooltip = tooltip
    }
end

HideNativeArmoryStats = function()
    -- Forever renders the player stats in CharacterStatsPaneScrollBox. The
    -- CharacterStatsPane frame is only the data/layout container, so hiding
    -- that frame alone leaves the native values visible beside our panel.
    local panes = {
        _G.CharacterStatsPaneScrollBox,
        _G.CharacterStatsPane,
        _G.CharacterStatsPanePetScrollBox,
    }

    if _G.CharacterFrame and _G.CharacterFrame.GetStatsPane then
        local ok, pane = pcall(_G.CharacterFrame.GetStatsPane, _G.CharacterFrame)
        if ok then panes[#panes + 1] = pane end
    end

    local seen = {}
    for _, pane in ipairs(panes) do
        if pane and pane ~= AR.StatsFrame and not seen[pane] then
            seen[pane] = true
            if not pane._ktNativeStatsSuppressed then
                pane._ktNativeStatsSuppressed = true
                if pane.HookScript then
                    pane:HookScript("OnShow", function(self) self:Hide() end)
                end
            end
            pane:Hide()
        end
    end
end

function AR:LayoutStatsPanel()
    local f = self.StatsFrame
    -- Forever can expose PaperDollFrame independently of the outer character frame.
    -- Prefer the paper-doll coordinate space there so the stats column follows
    -- the equipment layout instead of drifting over the model.
    local anchor = (IS_FOREVER and _G.PaperDollFrame) or _G.CharacterFrame or _G.PaperDollFrame
    if not f or not anchor then return end

    local statsWidth = tonumber(self.db and self.db.statsPanelWidth) or ARMORY_STATS_PANEL_WIDTH
    statsWidth = math.max(240, math.min(320, statsWidth))
    local configuredGap = tonumber(self.db and self.db.statsPanelRightGap)
    local rightOffset = configuredGap and -configuredGap or ARMORY_STATS_PANEL_DEFAULT_RIGHT_OFFSET
    -- The right equipment column is the visual boundary for this panel. Keep
    -- a small overlap so the native item buttons are not left floating in a
    -- second statistics column.
    local slot = _G.CharacterHandsSlot or _G.CharacterHeadSlot
    if slot and anchor.GetRight and slot.GetLeft then
        local frameRight = anchor:GetRight()
        local slotLeft = slot:GetLeft()
        if frameRight and slotLeft then
            local detectedOffset = slotLeft + 6 - frameRight
            if detectedOffset >= -120 and detectedOffset <= 120 then
                rightOffset = detectedOffset
            end
        end
    end

    f:SetWidth(statsWidth)
    f:ClearAllPoints()
    f:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", rightOffset, -6)
    f:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", rightOffset, 6)
end

function AR:CreateStatsPanel()
    if self.StatsFrame then
        HideNativeArmoryStats()
        return
    end
    HideNativeArmoryStats()

    local parent = _G.CharacterFrameInsetRight or _G.PaperDollFrame or _G.CharacterFrame

    if not parent then
        self.StatsFrame = nil
        return
    end

    if _G.CharacterFrame and _G.CharacterFrameInsetRight then
        local w = _G.CharacterFrame:GetWidth()
        if w and w < 700 then
            _G.CharacterFrame:SetWidth(w + 82)
            _G.CharacterFrameInsetRight:SetWidth(280)
        end
    end

    local frameParent = _G.PaperDollFrame or parent
    local f = CreateFrame("Frame", "KT_ArmoryStats", frameParent)
    -- Forever places CharacterFrameInsetRight across the paper-doll area.
    -- SetAllPoints() therefore covered the model and equipment slots. Keep
    -- stats in a dedicated right column and leave the paper-doll area visible.
    f:SetFrameStrata("DIALOG")
    f:SetFrameLevel((frameParent.GetFrameLevel and frameParent:GetFrameLevel() or 0) + 30)

    f.BackgroundBase = f:CreateTexture(nil, "BACKGROUND")
    f.BackgroundBase:SetAllPoints()
    f.BackgroundBase:SetColorTexture(0, 0, 0, 1)

    f:HookScript("OnSizeChanged", function(frame)
        if frame.Background then LayoutArmoryPanelTexture(frame.Background, frame) end
    end)

    f.GradientFill = f:CreateTexture(nil, "BACKGROUND", nil, 2)
    f.GradientFill:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    f.GradientFill:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)

    f.GradientShade = f:CreateTexture(nil, "BACKGROUND", nil, 3)
    f.GradientShade:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    f.GradientShade:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)

    f.TopGlow = f:CreateTexture(nil, "BACKGROUND", nil, 4)
    f.TopGlow:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    f.TopGlow:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)

    f.LeftGlow = f:CreateTexture(nil, "BACKGROUND", nil, 5)
    f.LeftGlow:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    f.LeftGlow:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, 1)

    f.BottomLine = f:CreateTexture(nil, "ARTWORK", nil, 1)
    f.BottomLine:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, 1)
    f.BottomLine:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
    if KT and KT.Pixel then KT.Pixel:SetHeight(f.BottomLine, 1) else f.BottomLine:SetHeight(1) end

    f.ScrollFrame = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    f.ScrollFrame:SetPoint("TOPLEFT", 10, -10)
    f.ScrollFrame:SetPoint("BOTTOMRIGHT", -20, 10)

    if f.ScrollFrame.ScrollBar then
        local sb = f.ScrollFrame.ScrollBar
        sb:ClearAllPoints()
        sb:SetPoint("TOPLEFT", f.ScrollFrame, "TOPRIGHT", 2, -16)
        sb:SetPoint("BOTTOMLEFT", f.ScrollFrame, "BOTTOMRIGHT", 2, 16)

        if sb.ScrollUpButton then sb.ScrollUpButton:Hide() end
        if sb.ScrollDownButton then sb.ScrollDownButton:Hide() end
        if sb.Top then sb.Top:Hide() end
        if sb.Bottom then sb.Bottom:Hide() end
        if sb.Middle then sb.Middle:Hide() end
        if sb.Background then sb.Background:Hide() end

        local track = sb:CreateTexture(nil, "BACKGROUND")
        track:SetPoint("TOP", sb, "TOP", 0, 16)
        track:SetPoint("BOTTOM", sb, "BOTTOM", 0, -16)
        track:SetWidth(4)
        track:SetColorTexture(0, 0, 0, 0.4)

        local thumb = sb:GetThumbTexture()
        if thumb then
            thumb:SetTexture("Interface\\Buttons\\WHITE8x8")
            if KT and KT.GetStyleAccentRGB then
                local r, g, b = KT:GetStyleAccentRGB()
                thumb:SetVertexColor(r, g, b, 1)
            else
                thumb:SetVertexColor(0.8, 0.8, 0.8, 1)
            end
            thumb:SetWidth(4)
        end
    end

    f.ScrollChild = CreateFrame("Frame", nil, f.ScrollFrame)
    f.ScrollChild:SetSize(250, 1)
    f.ScrollFrame:SetScrollChild(f.ScrollChild)
    f.ScrollFrame:HookScript("OnSizeChanged", function(self, width, height)
        if width > 0 then
            f.ScrollChild:SetWidth(width)
        end
    end)

    f.IlvlTitle = f.ScrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.IlvlTitle:SetFont(STANDARD_TEXT_FONT, 14, "OUTLINE")
    f.IlvlTitle:SetPoint("TOP", f.ScrollChild, "TOP", 0, -12)
    f.IlvlTitle:SetJustifyH("CENTER")
    f.IlvlTitle:Hide() -- Hide the 'Item Level' text itself as the user just wants the number
    f.IlvlTitle:SetText(LText("Item Level"))

    f.IlvlTitle:ClearAllPoints()
    f.IlvlTitle:SetPoint("TOP", f.ScrollChild, "TOP", 0, -11)
    f.IlvlTitle:SetJustifyH("CENTER")

    f.IlvlSepLeft = f.ScrollChild:CreateTexture(nil, "ARTWORK")
    f.IlvlSepLeft:SetSize(80, 8)
    f.IlvlSepLeft:SetPoint("RIGHT", f.IlvlTitle, "LEFT", -5, 1)
    f.IlvlSepLeft:SetTexture("Interface\\AddOns\\KullThranUI\\Libraries\\texture\\separator_armory.png")
    f.IlvlSepLeft:SetTexCoord(1, 0, 0, 1)
    f.IlvlSepLeft:Hide()

    f.IlvlSepRight = f.ScrollChild:CreateTexture(nil, "ARTWORK")
    f.IlvlSepRight:SetSize(80, 8)
    f.IlvlSepRight:SetPoint("LEFT", f.IlvlTitle, "RIGHT", 5, 1)
    f.IlvlSepRight:SetTexture("Interface\\AddOns\\KullThranUI\\Libraries\\texture\\separator_armory.png")
    f.IlvlSepRight:SetTexCoord(0, 1, 0, 1)
    f.IlvlSepRight:Hide()

    -- Keep Item Level centered directly under its title.
    f.Ilvl = f.ScrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.Ilvl:SetPoint("TOP", f.IlvlTitle, "BOTTOM", 0, -4)
    f.Ilvl:SetJustifyH("CENTER")

    f.IlvlPvP = f.ScrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.IlvlPvP:SetPoint("TOP", f.Ilvl, "BOTTOM", 0, -2)
    f.IlvlPvP:SetJustifyH("CENTER")
    f.IlvlPvP:SetFont(SafeFont(KT and KT.DEFAULT_FONT_NAME), 10, "OUTLINE")

    -- GearScore line under the item level (Forever only, see UpdateGearScoreLine).
    f.GearScore = f.ScrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.GearScore:SetPoint("TOP", f.Ilvl, "BOTTOM", 0, -2)
    f.GearScore:SetJustifyH("CENTER")
    f.GearScore:SetFont(SafeFont(KT and KT.DEFAULT_FONT_NAME), 12, "OUTLINE")
    f.GearScore:Hide()

    f.Stats = {}
    self.StatsFrame = f
    -- UpdateMyStats skips a hidden panel, so rebuild it when it shows (the
    -- Character panel can open on Progress and switch to Stats later).
    f:HookScript("OnShow", function() self:UpdateMyStats() end)
    self:LayoutStatsPanel()
    f:Hide()

    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(self, delta)
        if IsControlKeyDown() then
            local newScale = (AR.db.scale or 1) + (delta * 0.05)
            if newScale < 0.6 then newScale = 0.6 end
            if newScale > 1.6 then newScale = 1.6 end
            AR.db.scale = newScale
            if _G.CharacterFrame then _G.CharacterFrame:SetScale(newScale) end
        end
    end)


    self:ApplyStatsPanelTheme()
end

-- Resistances section, the same five schools in both clients.
function AR:AddResistances(statsList, unit)
    -- Camelot exposes the classic five schools.  Keep this entirely
    -- capability-driven: a missing enum/function or a secret return value
    -- simply omits that row instead of breaking the complete panel.
    local resistanceDefs = {
        { token = "DAMAGE_SCHOOL7", enum = "Arcane" },
        { token = "DAMAGE_SCHOOL3", enum = "Fire" },
        { token = "DAMAGE_SCHOOL5", enum = "Frost" },
        { token = "DAMAGE_SCHOOL4", enum = "Nature" },
        { token = "DAMAGE_SCHOOL6", enum = "Shadow" },
    }
    local resistanceRows = {}
    for _, definition in ipairs(resistanceDefs) do
        local resistance = ArmoryDamageClass(definition.token, definition.enum)
        if resistance and UnitResistance then
            local baseResistance, realResistance, effectiveResistance = SafeArmoryNumberCall(UnitResistance, unit, resistance.damageClass)
            local value = effectiveResistance or realResistance or baseResistance
            if value ~= nil then
                table.insert(resistanceRows, {
                    statKey = "resistance_" .. definition.enum:lower(),
                    statUnit = unit,
                    label = ArmoryLabel(ICONS[definition.enum], resistance.name, definition.enum),
                    value = FormatArmoryNumber(value),
                    numericValue = FormatArmoryNumber(value),
                    numericValueLabel = "Value",
                    color = self.db.resistanceColor or self.db.defenseColor or ARMORY_DEFENSE_COLOR,
                    tooltip = _G["RESISTANCE" .. tostring(resistance.damageClass) .. "_TOOLTIP"],
                    showLabel = true,
                })
            end
        end
    end
    if #resistanceRows > 0 then
        table.insert(statsList, {
            type = "header",
            label = _G.STAT_CATEGORY_RESISTANCE or "Resistances",
            color = self.db.resistanceHeaderColor or ARMORY_HEADER_DEFENSE,
        })
        for _, resistanceRow in ipairs(resistanceRows) do
            table.insert(statsList, resistanceRow)
        end
    end
end

-- statsList without the rows whose label is hidden and the sections left empty.
local function VisibleStats(statsList)
    local visibleStats = {}
    local pendingHeader
    for _, data in ipairs(statsList) do
        if data.type == "header" then
            pendingHeader = data
        elseif data.showLabel ~= false then
            if pendingHeader then
                table.insert(visibleStats, pendingHeader)
                pendingHeader = nil
            end
            table.insert(visibleStats, data)
        end
    end
    return visibleStats
end

-- The stats list shown in the panel (headers and stat entries, hidden labels
-- already dropped). Shared by the character panel and the options preview.
-- unit is "pet" for Forever's pet page.
function AR:CollectStats(unit)
    local statsList = {}
    if IS_FOREVER then
        unit = unit or "player"
        self:AddClientSheet(statsList, unit)
        self:AddResistances(statsList, unit)
        return VisibleStats(statsList)
    end
    unit = "player"
    local secondaryMode = self.db.secondaryStatDisplayMode or "percent"
    local spec = GetSpecialization()
    local _, class = UnitClass(unit)

    -- ATTRIBUTES
    local attrHeaderColor = self.db.attrHeaderColor or ARMORY_HEADER_ATTRIBUTE
    table.insert(statsList, { type = "header", label = _G["STAT_CATEGORY_ATTRIBUTES"] or "Attributes", color = attrHeaderColor })

    local primaryStatID = nil
    if class == "HUNTER" or class == "ROGUE" or class == "DEMONHUNTER" then primaryStatID = 2
    elseif class == "MAGE" or class == "WARLOCK" or class == "PRIEST" or class == "EVOKER" then primaryStatID = 4
    elseif class == "WARRIOR" or class == "DEATHKNIGHT" then primaryStatID = 1
    elseif class == "PALADIN" then primaryStatID = (spec == 1) and 4 or 1
    elseif class == "SHAMAN" then primaryStatID = (spec == 2) and 2 or 4
    elseif class == "MONK" then primaryStatID = (spec == 2) and 4 or 2
    elseif class == "DRUID" then primaryStatID = (spec == 1 or spec == 4) and 4 or 2 end

    if primaryStatID then
        local statVal, effectiveStat = SafeArmoryNumberCall(UnitStat, unit, primaryStatID)
        local statName = _G["SPELL_STAT"..primaryStatID.."_NAME"]
        local statColor = self.db.attrColor
        local icon = ""
        if primaryStatID == 1 then statColor = self.db.strengthColor; icon = ICONS.Strength
        elseif primaryStatID == 2 then statColor = self.db.agilityColor; icon = ICONS.Agility
        elseif primaryStatID == 4 then statColor = self.db.intellectColor; icon = ICONS.Intellect end

        local primaryValue = effectiveStat or statVal
        table.insert(statsList, {
            statKey = (primaryStatID == 1 and "strength") or (primaryStatID == 2 and "agility") or (primaryStatID == 4 and "intellect") or nil,
            label = ArmoryLabel(icon, statName, "Primary Stat"),
            value = primaryValue,
            numericValue = FormatArmoryNumber(primaryValue),
            numericValueLabel = "Value",
            color = statColor or self.db.attrColor,
            tooltip = _G["DEFAULT_STAT"..primaryStatID.."_TOOLTIP"],
            showLabel = primaryValue ~= nil and self:IsStatLabelVisible((primaryStatID == 1 and "strength") or (primaryStatID == 2 and "agility") or (primaryStatID == 4 and "intellect") or nil),
        })
    end

    local stamBase, stamEffective = SafeArmoryNumberCall(UnitStat, unit, 3)
    local staminaValue = stamEffective or stamBase
    table.insert(statsList, {
        statKey = "stamina",
        label = ArmoryLabel(ICONS.Stamina, _G["SPELL_STAT3_NAME"], "Stamina"),
        value = staminaValue,
        numericValue = FormatArmoryNumber(staminaValue),
        numericValueLabel = "Value",
        color = self.db.staminaColor or self.db.attrColor,
        tooltip = _G["DEFAULT_STAT3_TOOLTIP"],
        showLabel = staminaValue ~= nil and self:IsStatLabelVisible("stamina"),
    })
    local health = SafeArmoryNumberCall(UnitHealthMax, unit)
    local healthText = health and FormatArmoryNumber(health) or "—"
    table.insert(statsList, {
        statKey = "health",
        label = ArmoryLabel(ICONS.Health, _G["HEALTH"], "Health"),
        value = health or "—",
        numericValue = healthText,
        numericValueLabel = "Value",
        color = self.db.healthColor or self.db.attrColor,
        tooltip = _G["STAT_HEALTH_TOOLTIP"],
        showLabel = health ~= nil,
    })

    local mana = SafeArmoryNumberCall(UnitPowerMax, unit, 0)
    if mana and mana > 0 then
        local manaText = FormatArmoryNumber(mana)
        table.insert(statsList, {
            statKey = "mana",
            label = ArmoryLabel(ICONS.Mana, _G["MANA"], "Mana"),
            value = mana,
            numericValue = manaText,
            numericValueLabel = "Value",
            color = self.db.manaColor or self.db.attrColor,
            tooltip = _G["STAT_MANA_TOOLTIP"],
            showLabel = true,
        })
    end

    -- SECONDARY
    local secHeaderColor = self.db.enhHeaderColor or ARMORY_HEADER_SECONDARY
    table.insert(statsList, { type = "header", label = _G.STAT_CATEGORY_ENHANCEMENTS or "Secondary", color = secHeaderColor })

    local crit = SafeArmoryNumberCall(GetCritChance)
    local critRating = (CR_CRIT_MELEE and SafeArmoryNumberCall(GetCombatRating, CR_CRIT_MELEE)) or 0
    local critEntry = BuildSecondaryStatEntry(secondaryMode, ArmoryLabel(ICONS.Crit, _G["STAT_CRITICAL_STRIKE"], "Critical Strike"), crit, critRating, self.db.critColor, _G["CR_CRIT_TOOLTIP"])
    critEntry.statKey = "crit"; critEntry.showLabel = crit ~= nil and self:IsStatLabelVisible("crit"); table.insert(statsList, critEntry)

    local haste = GetArmoryHastePercent()
    local hasteRating = CR_HASTE_MELEE and SafeArmoryNumberCall(GetCombatRating, CR_HASTE_MELEE)
    local hasteEntry = BuildSecondaryStatEntry(secondaryMode, ArmoryLabel(ICONS.Haste, _G["STAT_HASTE"], "Haste"), haste, hasteRating, self.db.hasteColor, _G["STAT_HASTE_TOOLTIP"])
    hasteEntry.statKey = "haste"; hasteEntry.showLabel = haste ~= nil and self:IsStatLabelVisible("haste"); table.insert(statsList, hasteEntry)

    local mastery = SafeArmoryNumberCall(GetMasteryEffect)
    local masteryRating = (CR_MASTERY and SafeArmoryNumberCall(GetCombatRating, CR_MASTERY)) or 0
    local masteryEntry = BuildSecondaryStatEntry(secondaryMode, ArmoryLabel(ICONS.Mastery, _G["STAT_MASTERY"], "Mastery"), mastery, masteryRating, self.db.masteryColor, _G["STAT_MASTERY_TOOLTIP"])
    masteryEntry.statKey = "mastery"; masteryEntry.showLabel = mastery ~= nil and self:IsStatLabelVisible("mastery"); table.insert(statsList, masteryEntry)

    local versRating = CR_VERSATILITY_DAMAGE_DONE and SafeArmoryNumberCall(GetCombatRating, CR_VERSATILITY_DAMAGE_DONE)
    local versBonusA = SafeArmoryNumberCall(GetCombatRatingBonus, CR_VERSATILITY_DAMAGE_DONE)
    local versBonusB = SafeArmoryNumberCall(GetVersatilityBonus, CR_VERSATILITY_DAMAGE_DONE)
    local versAvailable = versRating ~= nil or versBonusA ~= nil or versBonusB ~= nil
    local vers = (versBonusA or 0) + (versBonusB or 0)
    local versEntry = BuildSecondaryStatEntry(secondaryMode, ArmoryLabel(ICONS.Versatility, _G["STAT_VERSATILITY"], "Versatility"), vers, versRating, self.db.versatilityColor, _G["CR_VERSATILITY_TOOLTIP"])
    versEntry.statKey = "versatility"; versEntry.showLabel = versAvailable and self:IsStatLabelVisible("versatility"); table.insert(statsList, versEntry)
    -- ATTACK
    table.insert(statsList, { type = "header", label = _G.STAT_CATEGORY_ATTACK or "Attack", color = {r=0.8, g=0.2, b=0.2, a=1} })

    -- UnitAttackPower can return secret numbers during combat.  Never perform
    -- arithmetic on the raw values; keep the row visible when unavailable.
    local apBase, apPos, apNeg = SafeArmoryNumberCall(UnitAttackPower, unit)
    local ap = apBase and apPos and apNeg and (apBase + apPos + apNeg) or nil
    local attackPowerText = ap and FormatArmoryNumber(ap) or "—"
    table.insert(statsList, {
        statKey = "attackpower",
        label = ArmoryLabel(ICONS.AttackPower, _G["STAT_ATTACK_POWER"], "Attack Power"),
        value = ap or "—",
        numericValue = attackPowerText,
        numericValueLabel = "Value",
        color = self.db.attackPowerColor or self.db.attrColor,
        tooltip = _G["STAT_ATTACK_POWER_TOOLTIP"],
        showLabel = ap ~= nil,
    })

    local mhSpeed, ohSpeed = SafeArmoryNumberCall(UnitAttackSpeed, unit)
    local asText = "—"
    if mhSpeed and mhSpeed > 0 then
        asText = string.format("%.2fs", mhSpeed)
    end
    if mhSpeed and ohSpeed and ohSpeed > 0 then
        asText = string.format("%.2fs / %.2fs", mhSpeed, ohSpeed)
    end
    table.insert(statsList, {
        statKey = "attackspeed",
        label = ArmoryLabel(ICONS.AttackSpeed, _G["STAT_ATTACK_SPEED"], "Attack Speed"),
        value = asText,
        color = self.db.attackSpeedColor or self.db.attrColor,
        tooltip = _G["STAT_ATTACK_SPEED_TOOLTIP"],
        showLabel = mhSpeed ~= nil or ohSpeed ~= nil,
    })

    local sp = SafeArmoryNumberCall(GetSpellBonusDamage, 7)
    if sp ~= nil then
        local spellPowerText = FormatArmoryNumber(sp)
        table.insert(statsList, {
            statKey = "spellpower",
            label = ArmoryLabel(ICONS.SpellPower, _G["STAT_SPELL_POWER"], "Spell Power"),
            value = sp,
            numericValue = spellPowerText,
            numericValueLabel = "Value",
            color = self.db.spellPowerColor or self.db.attrColor,
            tooltip = _G["STAT_SPELL_POWER_TOOLTIP"],
            showLabel = true,
        })
    end
    -- DEFENSE
    local defHeaderColor = ARMORY_HEADER_DEFENSE
    table.insert(statsList, { type = "header", label = _G.STAT_CATEGORY_DEFENSE or "Defense", color = defHeaderColor })

    local baseArmor, effectiveArmor = SafeArmoryNumberCall(UnitArmor, unit)
    table.insert(statsList, {
        statKey = "armor",
        label = ArmoryLabel(ICONS.Armor, _G["STAT_ARMOR"], "Armor"),
        value = effectiveArmor,
        numericValue = FormatArmoryNumber(effectiveArmor),
        numericValueLabel = "Value",
        color = self.db.armorColor or self.db.attrColor,
        tooltip = _G["STAT_ARMOR_TOOLTIP"],
        showLabel = effectiveArmor ~= nil and self:IsStatLabelVisible("armor"),
    })

    local dodge = SafeArmoryNumberCall(GetDodgeChance)
    local dodgeRating = (CR_DODGE and SafeArmoryNumberCall(GetCombatRating, CR_DODGE)) or 0
    local dodgeEntry = BuildSecondaryStatEntry(secondaryMode, ArmoryLabel(ICONS.Dodge, _G["STAT_DODGE"], "Dodge"), dodge, dodgeRating, self.db.dodgeColor, _G["CR_DODGE_TOOLTIP"])
    dodgeEntry.statKey = "dodge"; dodgeEntry.showLabel = dodge ~= nil and self:IsStatLabelVisible("dodge"); table.insert(statsList, dodgeEntry)

    local parry = SafeArmoryNumberCall(GetParryChance)
    local parryRating = (CR_PARRY and SafeArmoryNumberCall(GetCombatRating, CR_PARRY)) or 0
    local parryEntry = BuildSecondaryStatEntry(secondaryMode, ArmoryLabel(ICONS.Parry, _G["STAT_PARRY"], "Parry"), parry, parryRating, self.db.parryColor, _G["CR_PARRY_TOOLTIP"])
    parryEntry.statKey = "parry"; parryEntry.showLabel = parry ~= nil and self:IsStatLabelVisible("parry"); table.insert(statsList, parryEntry)

    local block = SafeArmoryNumberCall(GetBlockChance)
    local blockRating = (CR_BLOCK and SafeArmoryNumberCall(GetCombatRating, CR_BLOCK)) or 0
    local blockEntry = BuildSecondaryStatEntry(secondaryMode, ArmoryLabel(ICONS.Block, _G["STAT_BLOCK"], "Block"), block, blockRating, self.db.blockColor, _G["CR_BLOCK_TOOLTIP"])
    blockEntry.statKey = "block"; blockEntry.showLabel = block ~= nil and self:IsStatLabelVisible("block"); table.insert(statsList, blockEntry)

    self:AddResistances(statsList, unit)

    local genHeaderColor = ARMORY_HEADER_GENERAL
    table.insert(statsList, { type = "header", label = _G.STAT_CATEGORY_GENERAL or "General", color = genHeaderColor })

    local leech = SafeArmoryNumberCall(GetLifesteal)
    local leechRating = (CR_LIFESTEAL and SafeArmoryNumberCall(GetCombatRating, CR_LIFESTEAL)) or 0
    local leechEntry = BuildSecondaryStatEntry(secondaryMode, ArmoryLabel(ICONS.Leech, _G["STAT_LIFESTEAL"], "Lifesteal"), leech, leechRating, self.db.leechColor, _G["CR_LIFESTEAL_TOOLTIP"])
    leechEntry.statKey = "leech"; leechEntry.showLabel = leech ~= nil and self:IsStatLabelVisible("leech"); table.insert(statsList, leechEntry)

    local avoidance = SafeArmoryNumberCall(GetAvoidance)
    local avoidanceRating = (CR_AVOIDANCE and SafeArmoryNumberCall(GetCombatRating, CR_AVOIDANCE)) or 0
    local avoidanceEntry = BuildSecondaryStatEntry(secondaryMode, ArmoryLabel(ICONS.Avoidance, _G["STAT_AVOIDANCE"], "Avoidance"), avoidance, avoidanceRating, self.db.avoidanceColor, _G["CR_AVOIDANCE_TOOLTIP"])
    avoidanceEntry.statKey = "avoidance"; avoidanceEntry.showLabel = avoidance ~= nil and self:IsStatLabelVisible("avoidance"); table.insert(statsList, avoidanceEntry)

    local speed = GetArmorySpeedPercent()
    -- Speed is a total movement percentage, not a useful raw combat-rating
    -- number: CR_SPEED is normally 0 at base speed and makes the UI look broken.
    local speedEntry = BuildSecondaryStatEntry(secondaryMode, ArmoryLabel(ICONS.Speed, _G["STAT_SPEED"], "Speed"), speed, speed, self.db.speedColor, _G["CR_SPEED_TOOLTIP"], speed)
    speedEntry.statKey = "speed"; speedEntry.showLabel = speed ~= nil and self:IsStatLabelVisible("speed"); table.insert(statsList, speedEntry)
    return VisibleStats(statsList)
end

-- Blizzard's own stat tooltips. The client's PAPERDOLL_STATINFO setter for the
-- row's stat fills it as it fills a native stat frame (tooltip, tooltip2,
-- tooltip3 or onEnterFunc: total, base and gear bonus, and what the stat
-- gives), and the row then shows it the way CharacterStatFrameMixin:OnEnter
-- does. The row's own label and value stay as they are.
local NATIVE_STAT_KEYS = {
    strength = "STRENGTH", agility = "AGILITY", stamina = "STAMINA", intellect = "INTELLECT", spirit = "SPIRIT",
    health = "HEALTH", crit = "CRITCHANCE", haste = "HASTE", mastery = "MASTERY", versatility = "VERSATILITY",
    attackpower = "ATTACK_AP", attackspeed = "ATTACK_ATTACKSPEED", spellpower = "SPELLPOWER",
    armor = "ARMOR", dodge = "DODGE", parry = "PARRY", block = "BLOCK",
    leech = "LIFESTEAL", avoidance = "AVOIDANCE", speed = "SPEED",
    power = "POWER", movespeed = "MOVESPEED", mainhanddamage = "MAINHAND_DAMAGE", offhanddamage = "OFFHAND_DAMAGE",
    rangeddamage = "RANGED_DAMAGE", rangedattackpower = "RANGED_ATTACK_AP",
    hit = "HITCHANCE", expertise = "EXPERTISE", armorpen = "ARMORPEN",
    spellhealing = "SPELLHEALING", spellpenetration = "SPELLPENETRATION", defense = "DEFENSE", manaregen = "MANAREGEN",
    resistance_arcane = "ARCANE_RESIST", resistance_fire = "FIRE_RESIST", resistance_frost = "FROST_RESIST",
    resistance_nature = "NATURE_RESIST", resistance_shadow = "SHADOW_RESIST",
}
local NATIVE_STAT_FIELDS = { "tooltip", "tooltip2", "tooltip3", "onEnterFunc", "UpdateTooltip", "unit", "numericValue",
    "tooltipLabel", "damage", "dps", "attackSpeed", "offhandDamage", "offhandAttackSpeed" }
local nativeStatText

local function NativeStatInfo(statKey)
    local key = NATIVE_STAT_KEYS[statKey]
    if statKey == "mana" then
        -- Mana is the main power, or the druid's mana while shapeshifted.
        local powerType = UnitPowerType and UnitPowerType("player")
        key = powerType == 0 and "POWER" or "ALTERNATEMANA"
    end
    local statInfo = key and type(_G.PAPERDOLL_STATINFO) == "table" and _G.PAPERDOLL_STATINFO[key]
    return statInfo and type(statInfo.updateFunc) == "function" and statInfo or nil
end

local function NoOp() end

-- A row of the client's stats sheet: the number its setter returns (what the
-- sheet compares with hideAt), the text it writes and its label, both without
-- the client's colours so the panel's apply. nil when the client has no such
-- row, or its values are secret (combat); then the fourth return is the
-- setter's secret text, which can only be shown (CollectStatsForDisplay).
local function ClientStat(clientKey, unit)
    local statInfo = _G.PAPERDOLL_STATINFO[clientKey]
    if not (statInfo and type(statInfo.updateFunc) == "function") then return nil end
    local text, label
    local frame = {
        Show = NoOp, Hide = NoOp,
        Label = { SetText = function(_, value) label = value end },
        Value = { SetText = function(_, value) text = value end },
    }
    local ok, number = pcall(statInfo.updateFunc, frame, unit)
    if not ok then return nil end
    if issecretvalue and (issecretvalue(number) or issecretvalue(text) or issecretvalue(label)) then
        -- The list being built is missing this row (CollectStatsForDisplay).
        AR._statsSecretSeen = true
        if issecretvalue(text) then return nil, nil, nil, text end
        return nil
    end
    if text == nil then return nil end
    text = tostring(text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", "")
    -- The client writes its labels with STAT_FORMAT ("%s:").
    label = type(label) == "string" and label or ""
    local suffix = (_G.STAT_FORMAT or "%s:"):match("%%s(.*)$") or ""
    while suffix ~= "" and #label > #suffix and label:sub(-#suffix) == suffix do
        label = label:sub(1, -#suffix - 1)
    end
    return number, text, label
end

local function UnitStatValue(id)
    return function(unit)
        local base, effective = SafeArmoryNumberCall(UnitStat, unit, id)
        return effective or base
    end
end
-- What the panel adds to each row of the client's sheet: the row's key, its
-- icon, section (header colour) and colour setting, and how to read the value
-- without the sheet's setter (with the label for it) for the main rows.
local CLIENT_ROWS = {
    HEALTH = { "health", "Health", "general", "healthColor", function(unit) return (SafeArmoryNumberCall(UnitHealthMax, unit)) end, "HEALTH" },
    POWER = { "power", "Mana", "general", "manaColor" },
    MANAREGEN = { "manaregen", "Mana", "general", "manaColor" },
    MOVESPEED = { "movespeed", "MoveSpeed", "general", "speedColor" },
    STRENGTH = { "strength", "Strength", "attributes", "strengthColor", UnitStatValue(1), "SPELL_STAT1_NAME" },
    AGILITY = { "agility", "Agility", "attributes", "agilityColor", UnitStatValue(2), "SPELL_STAT2_NAME" },
    STAMINA = { "stamina", "Stamina", "attributes", "staminaColor", UnitStatValue(3), "SPELL_STAT3_NAME" },
    INTELLECT = { "intellect", "Intellect", "attributes", "intellectColor", UnitStatValue(4), "SPELL_STAT4_NAME" },
    SPIRIT = { "spirit", "Spirit", "attributes", "spiritColor", UnitStatValue(5), "SPELL_STAT5_NAME" },
    MAINHAND_DAMAGE = { "mainhanddamage", "MainHand", "weapons", "attackPowerColor" },
    OFFHAND_DAMAGE = { "offhanddamage", "OffHand", "weapons", "attackPowerColor" },
    RANGED_DAMAGE = { "rangeddamage", "Ranged", "weapons", "attackPowerColor" },
    ATTACK_AP = { "attackpower", "AttackPower", "weapons", "attackPowerColor" },
    RANGED_ATTACK_AP = { "rangedattackpower", "RangedPower", "weapons", "attackPowerColor" },
    HITCHANCE = { "hit", "Hit", "modifiers", "critColor" },
    CRITCHANCE = { "crit", "Crit", "modifiers", "critColor" },
    HASTE = { "haste", "Haste", "modifiers", "hasteColor" },
    EXPERTISE = { "expertise", "Expertise", "modifiers", "critColor" },
    ARMORPEN = { "armorpen", "ArmorPen", "modifiers", "critColor" },
    SPELLPOWER = { "spellpower", "SpellPower", "modifiers", "spellPowerColor" },
    SPELLHEALING = { "spellhealing", "SpellHealing", "modifiers", "spellPowerColor" },
    SPELLPENETRATION = { "spellpenetration", "SpellPen", "modifiers", "spellPowerColor" },
    DEFENSE = { "defense", "Defense", "defense", "armorColor" },
    DODGE = { "dodge", "Dodge", "defense", "dodgeColor" },
    BLOCK = { "block", "Block", "defense", "blockColor" },
    PARRY = { "parry", "Parry", "defense", "parryColor" },
    -- The seventh field reads the value as text while it is secret: the
    -- client's armor setter compares its bonus and fails then.
    ARMOR = { "armor", "Armor", "defense", "armorColor", function(unit) return (select(2, SafeArmoryNumberCall(UnitArmor, unit))) end, "STAT_ARMOR",
        function(unit) return BreakUpLargeNumbers((select(2, UnitArmor(unit)))) end },
}

-- Armor that auras take away (Sunder Armor, Faerie Fire...): the client's
-- negative bonus, or what the effective value lost against the base one.
-- Returns the amount and the armor without it; nil when nothing is missing
-- or the values are secret.
local ARMORY_ARMOR_REDUCED_COLOR = { r = 1, g = 0.25, b = 0.25, a = 1 }
local function ArmorReduction(unit)
    local base, effective, _, bonus = SafeArmoryNumberCall(UnitArmor, unit)
    if not effective then return nil end
    local reduction = 0
    if bonus and bonus < 0 then reduction = -bonus end
    if base and base - effective > reduction then reduction = base - effective end
    reduction = math.floor(reduction + 0.5)
    if reduction < 1 then return nil end
    return reduction, effective + reduction
end

-- Forever's stats are the client's own sheet: its sections, rows, order, labels
-- and values (PAPERDOLL_STATCATEGORIES and PAPERDOLL_STATINFO), with the rows
-- it hides left out. unit: "player", or "pet" for the pet page's sections.
function AR:AddClientSheet(statsList, unit)
    local db = self.db
    local categories = _G.PAPERDOLL_STATCATEGORIES
    if type(categories) ~= "table" or type(_G.PAPERDOLL_STATINFO) ~= "table" then return end
    local headerColors = {
        general = ARMORY_HEADER_GENERAL, attributes = db.attrHeaderColor or ARMORY_HEADER_ATTRIBUTE,
        weapons = { r = 0.8, g = 0.2, b = 0.2, a = 1 }, modifiers = db.enhHeaderColor or ARMORY_HEADER_SECONDARY,
        defense = ARMORY_HEADER_DEFENSE,
    }
    for _, category in ipairs(categories) do
        if (category.unit or "player") == unit then
            local header = { type = "header", label = category.categoryName or "", color = ARMORY_HEADER_GENERAL }
            table.insert(statsList, header)
            for _, stat in ipairs(category.stats) do
                local shown = (stat.unit or unit) == unit
                if shown and stat.showFunc then
                    local ok, show = pcall(stat.showFunc)
                    shown = ok and show and true or false
                end
                local row = CLIENT_ROWS[stat.stat] or {}
                local number, text, label, liveText
                if shown then
                    number, text, label, liveText = ClientStat(stat.stat, unit)
                    local hasLive = issecretvalue and issecretvalue(liveText)
                    if text == nil and row[5] then
                        -- The setter failed (its tooltip text is missing in some languages).
                        local value = row[5](unit)
                        if value ~= nil then number, text, label = value, FormatArmoryNumber(value), _G[row[6]] end
                    end
                    if text == nil and not hasLive and row[7] and issecretvalue then
                        local ok, value = pcall(row[7], unit)
                        if ok and issecretvalue(value) then
                            liveText, hasLive = value, true
                            self._statsSecretSeen = true
                        end
                    end
                    -- In combat the row keeps its last readable value; this
                    -- text, which can only be shown, replaces it on the panel.
                    if text == nil and hasLive and row[1] and self._liveStatTexts then
                        self._liveStatTexts[row[1]] = { text = liveText }
                    end
                end
                if text ~= nil and (stat.hideAt == nil or number ~= stat.hideAt) then
                    local icon = ICONS[row[2]]
                    if stat.stat == "POWER" and UnitPowerType and UnitPowerType(unit) ~= 0 then icon = ICONS.AttackSpeed end
                    -- The pet's Combat section mixes rows of several of the player's.
                    local section = category.categoryName == _G.STAT_CATEGORY_COMBAT and "weapons" or row[3]
                    header.color = headerColors[section] or header.color
                    local entry = {
                        statKey = row[1],
                        statUnit = unit,
                        label = ArmoryLabel(icon, label),
                        value = text,
                        color = db[row[4]] or db.attrColor,
                        showLabel = self:IsStatLabelVisible(row[1]),
                    }
                    if stat.stat == "ARMOR" then
                        local reduction, unreduced = ArmorReduction(unit)
                        if reduction then
                            entry.valueColor = ARMORY_ARMOR_REDUCED_COLOR
                            entry.armorReduction, entry.armorUnreduced = reduction, unreduced
                        end
                    end
                    table.insert(statsList, entry)
                end
            end
        end
    end
end

local function ShowNativeStatTooltip(row)
    local statInfo = NativeStatInfo(row.statKey)
    if not statInfo then return false end
    if not nativeStatText then
        nativeStatText = CreateFrame("Frame")
        nativeStatText:Hide()
        nativeStatText.Label = nativeStatText:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        nativeStatText.Value = nativeStatText:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    end
    for _, field in ipairs(NATIVE_STAT_FIELDS) do row[field] = nil end
    -- The setter writes its label and value into these, and may show or hide the frame.
    local label, value, show, hide = row.Label, row.Value, rawget(row, "Show"), rawget(row, "Hide")
    row.Label, row.Value, row.Show, row.Hide = nativeStatText.Label, nativeStatText.Value, NoOp, NoOp
    local ok = pcall(statInfo.updateFunc, row, row.statUnit or "player")
    row.Label, row.Value, row.Show, row.Hide = label, value, show, hide
    if not ok then return false end

    GameTooltip:Hide()
    if type(row.onEnterFunc) == "function" then
        if pcall(row.onEnterFunc, row) and GameTooltip:IsOwned(row) then return true end
        return false
    end
    -- In combat the setter can store secret strings; they cannot be compared,
    -- so the stat's own description is shown instead.
    if issecretvalue and (issecretvalue(row.tooltip) or issecretvalue(row.tooltip2) or issecretvalue(row.tooltip3)) then
        return false
    end
    if type(row.tooltip) ~= "string" or row.tooltip == "" then return false end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetText(row.tooltip)
    local color = NORMAL_FONT_COLOR or { r = 1, g = 0.82, b = 0 }
    if row.tooltip2 then GameTooltip:AddLine(row.tooltip2, color.r, color.g, color.b, true) end
    if row.tooltip3 then GameTooltip:AddLine(row.tooltip3, color.r, color.g, color.b, true) end
    GameTooltip:Show()
    return true
end

-- After the row's colours and Visual Style: a value colour of its own (armor
-- reduced by auras), and in combat the secret text of a hidden row. That text
-- goes on a second FontString drawn over the old value, which stays laid out
-- but invisible: a FontString given a secret text can no longer be measured.
local function ApplyRowValueOverrides(row, data)
    local color = data.type ~= "header" and data.valueColor
    if color then row.Value:SetTextColor(color.r, color.g, color.b, color.a or 1) end
    local live = row.LiveValue
    if data.type ~= "header" and data.hasLiveValue then
        if not live then
            live = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            live:SetWordWrap(false)
            live:SetJustifyH("RIGHT")
            row.LiveValue = live
        end
        local font, size, flags = row.Value:GetFont()
        if font then live:SetFont(font, size, flags) end
        live:SetTextColor(row.Value:GetTextColor())
        live:SetShadowColor(row.Value:GetShadowColor())
        live:SetShadowOffset(row.Value:GetShadowOffset())
        live:ClearAllPoints()
        live:SetPoint("RIGHT", row.Value, "RIGHT")
        if pcall(live.SetText, live, data.liveValue) then
            live:Show()
            row.Value:SetAlpha(0)
            return
        end
    end
    if live then live:Hide() end
    row.Value:SetAlpha(1)
end

-- Tooltip lines the panel adds to a stat: the armor auras take away, and in
-- combat the value the row last read (the panel shows the current one).
local function AddRowValueLines(row)
    local added = false
    if row.armorReduction then
        local red = RED_FONT_COLOR or ARMORY_ARMOR_REDUCED_COLOR
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(string.format(LText("Reduced by auras: -%s"), FormatArmoryNumber(row.armorReduction)), red.r, red.g, red.b, true)
        GameTooltip:AddLine(string.format(LText("Without the reduction: %s"), FormatArmoryNumber(row.armorUnreduced)), 1, 1, 1, true)
        added = true
    end
    if row.outOfCombatValue ~= nil then
        local color = NORMAL_FONT_COLOR or { r = 1, g = 0.82, b = 0 }
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(string.format(LText("Last value out of combat: %s"), tostring(row.outOfCombatValue)), color.r, color.g, color.b, true)
        added = true
    end
    return added
end

-- Draws statsList on host (a scroll child) reusing the row frames in rows.
-- ctx: font, size, headerFont, headerSize, headerOutline, spacing,
-- sectionSpacing, contentWidth, startY, statTokens, noMouse (rows without
-- tooltips, e.g. under the options preview's click area). Returns the content height.
function AR:LayoutStatRows(host, rows, statsList, ctx)
    local font, size = ctx.font, ctx.size
    local headerFont, headerSize, headerOutline = ctx.headerFont, ctx.headerSize, ctx.headerOutline
    local spacing, sectionSpacing = ctx.spacing, ctx.sectionSpacing
    local contentWidth, startY, statTokens = ctx.contentWidth, ctx.startY, ctx.statTokens
    local scrollChild = host
    local prevFrame = nil
    local totalHeight = math.abs(startY)

    local statBandIndex = 0
    for i, data in ipairs(statsList) do
        local row = rows[i]
        if not row then
            row = CreateFrame("Frame", nil, scrollChild)
            row:SetSize(contentWidth, 20)

            row.Icon = row:CreateTexture(nil, "OVERLAY")
            row.Icon:SetSize(14, 14)
            row.Icon:SetPoint("LEFT", row, "LEFT", 10, -2)
            row.Icon:Hide()

            row.Label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            row.Label:SetPoint("LEFT", row, "LEFT", 10, -2)
            row.Label:SetWordWrap(false)
            row.Label:SetNonSpaceWrap(false)
            row.Label:SetJustifyH("LEFT")
            row.Label:SetMaxLines(1)

            row.Value = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            row.Value:SetPoint("RIGHT", row, "RIGHT", -10, -2)
            row.Value:SetWordWrap(false)
            row.Value:SetJustifyH("RIGHT")
            row.Value:SetWordWrap(false)
            row.Value:SetNonSpaceWrap(false)

            row.RightLine = row:CreateTexture(nil, "ARTWORK")
            row.RightLine:SetSize(1, 1)
            row.RightLine:Hide()

            row.LeftLine = row:CreateTexture(nil, "ARTWORK")
            row.LeftLine:SetSize(1, 1)
            row.LeftLine:Hide()

            row:EnableMouse(true)
            row:SetScript("OnEnter", function(self)
                if ShowNativeStatTooltip(self) then
                    if AddRowValueLines(self) then GameTooltip:Show() end
                    return
                end
                -- Without the client's stat data (or with secret values in
                -- combat), the stat's general description.
                if not self.kuiTooltip and self.outOfCombatValue == nil then return end
                GameTooltip:Hide()
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:ClearLines()
                local rawLabel = self.label or ""
                rawLabel = rawLabel:gsub("|T.-|t%s*", "")
                GameTooltip:SetText(rawLabel, 1, 1, 1)
                if self.kuiTooltip then
                    GameTooltip:AddLine(SanitizeArmoryTooltip(self.kuiTooltip, self.percentValueText or self.numericValueText), nil, nil, nil, true)
                end
                AddRowValueLines(self)
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function(self)
                self.UpdateTooltip = nil
                GameTooltip:Hide()
            end)

            rows[i] = row
        end

        row:ClearAllPoints()
        row:SetWidth(contentWidth)

        local rowHeight = 20
        if data.type == "header" then rowHeight = 22 end

        local rowSpacing = spacing
        if i > 1 and data.type == "header" then
            rowSpacing = sectionSpacing
        end

        if i == 1 then
            row:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, startY)
            row:SetPoint("TOPRIGHT", scrollChild, "TOPRIGHT", 0, startY)
        else
            row:SetPoint("TOPLEFT", prevFrame, "BOTTOMLEFT", 0, -rowSpacing)
            row:SetPoint("TOPRIGHT", prevFrame, "BOTTOMRIGHT", 0, -rowSpacing)
        end

        row:SetHeight(rowHeight)
        totalHeight = totalHeight + rowHeight + rowSpacing

        row.Label:Hide()
        row.Value:Hide()
        if row.RightLine then row.RightLine:Hide() end
        if row.LeftLine then row.LeftLine:Hide() end
        row.kuiTooltip = nil
        row.statKey = nil
        row.statUnit = nil
        row.label = nil
        row.numericValueText = nil
        row.numericValueLabel = nil
        row.percentValueText = nil
        row.armorReduction, row.armorUnreduced, row.outOfCombatValue = nil, nil, nil
        row:EnableMouse(false)
        row.Label:SetWidth(contentWidth - 20)
        row.Value:SetWidth(contentWidth - 20)

        if data.type == "header" then
            row.Label:Show()
            row.Label:SetFont(headerFont, headerSize, headerOutline)
            row.Label:SetText(data.label)
            row.Label:SetWidth(0)

            if data.color then
                row.Label:SetTextColor(data.color.r, data.color.g, data.color.b)
            else
                row.Label:SetTextColor(0.8, 0.8, 0.2)
            end

            row.Label:ClearAllPoints()
            row.Label:SetPoint("CENTER", row, "CENTER", 0, -3)
            row.Label:SetWordWrap(false)
            row.Label:SetJustifyH("CENTER")

            if not row.LeftLine then
                row.LeftLine = row:CreateTexture(nil, "ARTWORK")
            end

            -- Size the separators from the real header label width. Fixed
            -- 80px lines overlapped short panels and localized headings.
            local headerLabelWidth = row.Label.GetStringWidth and row.Label:GetStringWidth() or 0
            local headerGap = 5
            local headerLineWidth = math.max(0, math.floor((row:GetWidth() - headerLabelWidth - (headerGap * 2)) / 2))

            row.LeftLine:ClearAllPoints()
            row.LeftLine:SetPoint("RIGHT", row.Label, "LEFT", -headerGap, 1)
            row.LeftLine:SetSize(headerLineWidth, 8)
            row.LeftLine:SetTexture("Interface\\AddOns\\KullThranUI\\Libraries\\texture\\separator_armory.png")
            row.LeftLine:SetTexCoord(1, 0, 0, 1)
            row.LeftLine:SetShown(headerLineWidth >= 8)

            row.RightLine:ClearAllPoints()
            row.RightLine:SetPoint("LEFT", row.Label, "RIGHT", headerGap, 1)
            row.RightLine:SetSize(headerLineWidth, 8)
            row.RightLine:SetTexture("Interface\\AddOns\\KullThranUI\\Libraries\\texture\\separator_armory.png")
            row.RightLine:SetTexCoord(0, 1, 0, 1)
            row.RightLine:SetShown(headerLineWidth >= 8)
            if data.color then
                row.LeftLine:SetVertexColor(data.color.r, data.color.g, data.color.b, 1)
                row.RightLine:SetVertexColor(data.color.r, data.color.g, data.color.b, 1)
            else
                row.LeftLine:SetVertexColor(0.8, 0.8, 0.2, 1)
                row.RightLine:SetVertexColor(0.8, 0.8, 0.2, 1)
            end

        else
            local labelText = tostring(data.label or "")
            local valueText = ""
            local formatMode = self.db.statFormatMode or "BOTH"

            if data.numericValue and data.percentValue then
                if formatMode == "NUMERIC" then
                    valueText = data.numericValue
                elseif formatMode == "PERCENT" then
                    valueText = data.percentValue
                else
                    valueText = string.format("%s (%s)", data.numericValue, data.percentValue)
                end
            else
                valueText = tostring(data.numericValue or data.percentValue or data.value or "")
            end
            row.Label:Show()
            row.Value:Show()
            row.kuiTooltip = data.tooltip
            row.statKey = data.statKey
            row.statUnit = data.statUnit
            row.label = labelText
            row.numericValueText = data.numericValue and tostring(data.numericValue) or nil
            row.numericValueLabel = data.numericValueLabel
            row.percentValueText = data.percentValue
            row.armorReduction, row.armorUnreduced = data.armorReduction, data.armorUnreduced
            row.outOfCombatValue = data.outOfCombatValue
            local hasTooltip = (data.tooltip ~= nil and data.tooltip ~= "") or NativeStatInfo(data.statKey) ~= nil
            row:EnableMouse(not ctx.noMouse and hasTooltip)

            row.Label:SetFont(font, tonumber(size) or 11, "OUTLINE")
            row.Value:SetFont(font, tonumber(size) or 11, "OUTLINE")

            local prefixIcon, cleanLabel = string.match(labelText, "^(|T.-|t%s*)(.*)$")
            if not prefixIcon then
                cleanLabel = labelText
                row.Icon:Hide()
                row.Label:SetPoint("LEFT", row, "LEFT", 10, -2)
            else
                local texPath = string.match(prefixIcon, "|T([^:]+)")
                if texPath then
                    row.Icon:SetTexture(tonumber(texPath) or texPath)
                    row.Icon:SetTexCoord(5/64, 59/64, 5/64, 59/64)
                    row.Icon:Show()
                    row.Label:SetPoint("LEFT", row.Icon, "RIGHT", 4, 0)
                else
                    row.Icon:Hide()
                    row.Label:SetPoint("LEFT", row, "LEFT", 10, -2)
                end
            end

            row.Value:SetText(valueText)
            row.Value:ClearAllPoints()
            row.Value:SetPoint("RIGHT", row, "RIGHT", -10, -2)

            -- Size the value column from the actual rendered text. The old fixed
            -- 115px column left too little room for labels such as Critical Strike
            -- and allowed the two FontStrings to visually overlap.
            local valueTextWidth = row.Value.GetStringWidth and row.Value:GetStringWidth() or 0
            local valueWidth = math.min(125, math.max(28, valueTextWidth + 8))
            row.Value:SetWidth(valueWidth)

            local inset = 10
            local columnGap = 6
            local iconOffset = row.Icon:IsShown() and 18 or 0
            local labelStart = inset + iconOffset
            local labelWidth = math.max(1, contentWidth - inset - valueWidth - columnGap - labelStart)
            local function utf8_safe_truncate(str, limit)
                local len = string.len(str)
                local chars = 0
                local offset = 1
                while offset <= len and chars < limit do
                    local b = string.byte(str, offset)
                    if not b then break end
                    if b < 128 then offset = offset + 1
                    elseif b < 224 then offset = offset + 2
                    elseif b < 240 then offset = offset + 3
                    else offset = offset + 4 end
                    chars = chars + 1
                end
                if offset <= len then
                    chars = 0
                    local newOffset = 1
                    local ellipsisLimit = math.max(1, limit - 3)
                    while newOffset <= len and chars < ellipsisLimit do
                        local b = string.byte(str, newOffset)
                        if not b then break end
                        if b < 128 then newOffset = newOffset + 1
                        elseif b < 224 then newOffset = newOffset + 2
                        elseif b < 240 then newOffset = newOffset + 3
                        else newOffset = newOffset + 4 end
                        chars = chars + 1
                    end
                    return string.sub(str, 1, newOffset - 1) .. "..."
                end
                return str
            end

            local function utf8_length(str)
                local count = 0
                local offset = 1
                local len = string.len(str)
                while offset <= len do
                    local b = string.byte(str, offset)
                    if not b then break end
                    if b < 128 then offset = offset + 1
                    elseif b < 224 then offset = offset + 2
                    elseif b < 240 then offset = offset + 3
                    else offset = offset + 4 end
                    count = count + 1
                end
                return count
            end

            -- Keep the complete label whenever it fits. Only truncate after
            -- measuring the rendered FontString, rather than estimating a
            -- fixed number of pixels per character.
            row.Label:SetWidth(labelWidth)
            row.Label:SetText(cleanLabel)
            if row.Label.GetStringWidth and row.Label:GetStringWidth() > labelWidth then
                local limit = utf8_length(cleanLabel)
                local fittedLabel = cleanLabel
                while limit > 1 do
                    limit = limit - 1
                    local candidate = utf8_safe_truncate(cleanLabel, limit)
                    row.Label:SetText(candidate)
                    fittedLabel = candidate
                    if row.Label:GetStringWidth() <= labelWidth then
                        break
                    end
                end
                cleanLabel = fittedLabel
            end
            row.Label:SetText(cleanLabel)
            row.Label:ClearAllPoints()
            -- A row reused from a section header keeps its centred text otherwise.
            row.Label:SetJustifyH("LEFT")
            -- Use one explicit label column. Anchoring both sides and then
            -- setting a width allowed FontStrings/icons to paint over values.
            row.Label:SetPoint("LEFT", row, "LEFT", labelStart, -2)
            row.Label:SetWidth(labelWidth)
            if self.db.colorStats and data.color then
                row.Label:SetTextColor(data.color.r, data.color.g, data.color.b)
            else
                row.Label:SetTextColor(1, 1, 1)
            end

            if self.db.colorStatValues ~= false and data.color then
                row.Value:SetTextColor(data.color.r, data.color.g, data.color.b)
            elseif self.db.statValueColor then
                local c = self.db.statValueColor
                row.Value:SetTextColor(c.r, c.g, c.b, c.a or 1)
            else
                row.Value:SetTextColor(1, 1, 1)
            end
        end

        if data.type == "header" then statBandIndex = 0 else statBandIndex = statBandIndex + 1 end
        if ns.ArmoryStatStyle then
            ns.ArmoryStatStyle:Apply(row, data, statBandIndex, statTokens, data.type ~= "header" and ArmoryStatGlyph(data.label) or nil)
        end
        ApplyRowValueOverrides(row, data)
        row:Show()
        prevFrame = row
    end
    for i = #statsList + 1, #rows do
        rows[i]:Hide()
    end
    return totalHeight
end

-- Forever: the line under the average item level shows the player's
-- GearScore instead of the PvP item level, centred under it. Armory_Options
-- (shared with Retail) asks AR.ItemLevelLine for its options, its preview
-- and its height; Retail has no ItemLevelLine and keeps the PvP line.
local GEARSCORE_DEFAULT_SIZE, GEARSCORE_DEFAULT_OFFSET_Y = 12, -2
local ItemLevelLine
if IS_FOREVER and KT and KT.GearScore then
    ItemLevelLine = {}

    local function Settings(db)
        return SafeFont(db.gearScoreFont or db.avgIlvlFont or db.statFont, STANDARD_TEXT_FONT),
            tonumber(db.gearScoreFontSize) or GEARSCORE_DEFAULT_SIZE,
            db.gearScoreOutline or "OUTLINE",
            tonumber(db.gearScoreOffsetY) or GEARSCORE_DEFAULT_OFFSET_Y
    end

    local function Text(db, valueText)
        valueText = valueText or "..."
        if db.gearScoreShowLabel == false then return valueText end
        return LText("GearScore:") .. " " .. valueText
    end

    -- Places, styles and fills the line under the item level value.
    function ItemLevelLine:Draw(line, anchor, db, valueText)
        if db.showAvgIlvl == false or db.showGearScore == false then
            line:Hide()
            return
        end
        local font, size, outline, offsetY = Settings(db)
        line:ClearAllPoints()
        -- Always centred under the item level: no horizontal offset.
        line:SetPoint("TOP", anchor, "BOTTOM", 0, offsetY)
        line:SetJustifyH("CENTER")
        line:SetFont(font, size, outline)
        line:SetTextColor(1, 1, 1, 1)
        line:SetText(Text(db, valueText))
        line:Show()
    end

    -- Height the line adds below the item level, beyond the room a
    -- 10 px line at the default offset already has.
    function ItemLevelLine:ExtraHeight(db)
        if not db or db.showAvgIlvl == false or db.showGearScore == false then return 0 end
        local _, size, _, offsetY = Settings(db)
        return math.max(0, size - 10) + math.max(0, -2 - offsetY)
    end

    function ItemLevelLine:DrawPreview(line, anchor, db)
        self:Draw(line, anchor, db, (KT.GearScore:GetUnitText("player")))
        return true
    end

    -- The "GearScore" block of the options page, in place of "PvP Item Level".
    function ItemLevelLine:AddOptions(cols, AddOptionBlock, W, refresh, fontValues, db)
        AddOptionBlock(cols, "right", "GearScore", function(container)
            local by, h = 0, 0
            _, h = W:Toggle(container, "Show GearScore", -by,
                function() return db.showGearScore ~= false end,
                function(v) db.showGearScore = v and true or false; refresh() end); by = by + h
            _, h = W:Toggle(container, "Show Label", -by,
                function() return db.gearScoreShowLabel ~= false end,
                function(v) db.gearScoreShowLabel = v and true or false; refresh() end); by = by + h
            _, h = W:Dropdown(container, "Font", -by, fontValues,
                function() return db.gearScoreFont or db.avgIlvlFont or db.statFont end,
                function(v) db.gearScoreFont = v; refresh() end); by = by + h
            _, h = W:Slider(container, "Size", -by,
                function() return tonumber(db.gearScoreFontSize) or GEARSCORE_DEFAULT_SIZE end,
                function(v) db.gearScoreFontSize = v; refresh() end, 8, 32, 1); by = by + h
            _, h = W:Dropdown(container, "Outline", -by,
                { NONE = "None", OUTLINE = "Outline", THICKOUTLINE = "Thick Outline" },
                function() return db.gearScoreOutline or "OUTLINE" end,
                function(v) db.gearScoreOutline = v; refresh() end,
                { "NONE", "OUTLINE", "THICKOUTLINE" }); by = by + h
            _, h = W:Slider(container, "Y Offset", -by,
                function() return tonumber(db.gearScoreOffsetY) or GEARSCORE_DEFAULT_OFFSET_Y end,
                function(v) db.gearScoreOffsetY = v; refresh() end, -30, 20, 1); by = by + h
            return by
        end)
    end
end
AR.ItemLevelLine = ItemLevelLine

-- The player's GearScore line (Forever). Items still loading are scored
-- again shortly (a few tries; a gear change starts over).
function AR:UpdateGearScoreLine(showIlvl)
    local f = self.StatsFrame
    local line = f and f.GearScore
    if not line then return end
    if not (ItemLevelLine and showIlvl) then
        line:Hide()
        return
    end
    local text, complete = KT.GearScore:GetUnitText("player")
    ItemLevelLine:Draw(line, f.Ilvl, self.db, text)
    if not line:IsShown() then return end

    if text and not complete then
        self._gearScoreRetries = (self._gearScoreRetries or 0) + 1
        if self._gearScoreRetries <= 8 and not self._gearScoreRetryQueued then
            self._gearScoreRetryQueued = true
            C_Timer.After(0.5, function()
                self._gearScoreRetryQueued = nil
                if self.StatsFrame and self.StatsFrame:IsShown() then self:UpdateMyStats() end
            end)
        end
    else
        self._gearScoreRetries = 0
    end
end

function AR:UpdateMyStats()
    -- PaperDollFrame_UpdateStats also runs while the character panel is
    -- hidden; do not rebuild the complete stats list in that path.

    if not self.StatsFrame then return end
    if (self.StatsFrame.IsShown and not self.StatsFrame:IsShown()) then return end

    local LSM = LibStub("LibSharedMedia-3.0", true)
    local font = SafeFont(self.db.statFont, STANDARD_TEXT_FONT)
    local size = self.db.statFontSize or 11

    local headerFontName = self.db.headerFont or "Friz Quadrata TT"
    local headerFont = SafeFont(headerFontName, STANDARD_TEXT_FONT)
    local headerOutline = self.db.headerOutline or "OUTLINE"
    local headerSize = size + 2

    self:ApplyStatsPanelTheme()

    local showIlvl = self.db.showAvgIlvl and self.statsUnit ~= "pet"
    if showIlvl then
        local avg, avgEquipped, avgPvp = SafeArmoryNumberCall(GetAverageItemLevel)
        local ilvlText = ""
        if avg and avgEquipped and self.db.avgIlvlDecimals then
            ilvlText = string.format("%.1f / %.1f", avgEquipped, avg)
        elseif avg and avgEquipped then
            ilvlText = string.format("%d / %d", math.floor(avgEquipped), math.floor(avg))
        end
        self.StatsFrame.Ilvl:SetText(ilvlText)

        if not ItemLevelLine and avgPvp and avgPvp > 0 and self.db.showAvgIlvlPvP ~= false then
            local pvpValue = self.db.avgIlvlPvPDecimals and string.format("%.1f", avgPvp) or tostring(math.floor(avgPvp))
            local pvpText = self.db.avgIlvlPvPShowLabel == false and pvpValue or ("PvP: " .. pvpValue)
            local pvpFontName = self.db.avgIlvlPvPFont or self.db.avgIlvlFont or self.db.statFont
            local pvpFont = SafeFont(pvpFontName, STANDARD_TEXT_FONT)
            local pvpColor = self.db.avgIlvlPvPColor or ARMORY_PVP_ILVL_COLOR

            self.StatsFrame.IlvlPvP:ClearAllPoints()
            self.StatsFrame.IlvlPvP:SetPoint("TOP", self.StatsFrame.Ilvl, "BOTTOM", tonumber(self.db.avgIlvlPvPOffsetX) or 0, tonumber(self.db.avgIlvlPvPOffsetY) or -2)
            self.StatsFrame.IlvlPvP:SetFont(pvpFont, tonumber(self.db.avgIlvlPvPFontSize) or 10, self.db.avgIlvlPvPOutline or "OUTLINE")
            self.StatsFrame.IlvlPvP:SetText(pvpText)
            self.StatsFrame.IlvlPvP:SetTextColor(pvpColor.r or 0, pvpColor.g or 0.5, pvpColor.b or 1, pvpColor.a or 1)
            self.StatsFrame.IlvlPvP:Show()
        else
            if self.StatsFrame.IlvlPvP then self.StatsFrame.IlvlPvP:Hide() end
        end

        local ilvlSize = self.db.avgIlvlFontSize or 20
        local ilvlColor = self.db.avgIlvlColor or self.db.itemLevelColor or ARMORY_ILVL_PURPLE
        local ilvlFont = SafeFont(self.db.avgIlvlFont, font)
        local ilvlOutline = self.db.avgIlvlOutline or "OUTLINE"

        self.StatsFrame.Ilvl:SetFont(ilvlFont, ilvlSize, ilvlOutline)
        self.StatsFrame.Ilvl:SetJustifyH("CENTER")
        self.StatsFrame.Ilvl:SetTextColor(ilvlColor.r, ilvlColor.g, ilvlColor.b)
        self.StatsFrame.Ilvl:Show()

        if self.db.ilvlHeaderColor then
            local c = self.db.ilvlHeaderColor
            self.StatsFrame.IlvlTitle:SetTextColor(c.r, c.g, c.b)
            self.StatsFrame.IlvlSepRight:SetVertexColor(c.r, c.g, c.b, 1)
            if self.StatsFrame.IlvlSepLeft then self.StatsFrame.IlvlSepLeft:SetVertexColor(c.r, c.g, c.b, 1) end
        end
        self.StatsFrame.IlvlTitle:SetFont(headerFont, headerSize, headerOutline)
        self.StatsFrame.IlvlTitle:SetJustifyH("CENTER")
        self.StatsFrame.IlvlTitle:Show()
        self.StatsFrame.IlvlSepRight:Show()
        if self.StatsFrame.IlvlSepLeft then self.StatsFrame.IlvlSepLeft:Show() end
    else
        self.StatsFrame.Ilvl:Hide()
        self.StatsFrame.IlvlPvP:Hide()
        self.StatsFrame.IlvlTitle:Hide()
        self.StatsFrame.IlvlSepRight:Hide()
        if self.StatsFrame.IlvlSepLeft then self.StatsFrame.IlvlSepLeft:Hide() end
    end

    self:UpdateGearScoreLine(showIlvl)

    -- Visual Style look (ArmoryStatStyle): the item level block here, the rows
    -- in the loop below. Without tokens the current look stays.
    local statTokens = ns.ArmoryStyles and ns.ArmoryStyles:Get(self:GetStyleKey()).stats
    if ns.ArmoryStatStyle then
        local f = self.StatsFrame
        ns.ArmoryStatStyle:ItemLevel(f.ScrollChild, { title = f.IlvlTitle, lines = { f.IlvlSepLeft, f.IlvlSepRight }, value = f.Ilvl, pvp = f.IlvlPvP }, statTokens)
    end

    local statsList = self:CollectStatsForDisplay()

    local scrollChild = self.StatsFrame.ScrollChild
    local prevFrame = nil
    local spacing = self.db.statSpacing or 3
    spacing = math.max(0, tonumber(spacing) or 3)
    local sectionSpacing = math.max(spacing + 6, math.floor((size or 12) * 0.66))
    local contentWidth = tonumber(scrollChild:GetWidth()) or 250
    if contentWidth <= 0 then contentWidth = 250 end

    local startY = -14
    if showIlvl then
        local ilvlSize = self.db.avgIlvlFontSize or 20
        local pvpExtraHeight = 0
        if ItemLevelLine then
            pvpExtraHeight = ItemLevelLine:ExtraHeight(self.db)
        elseif self.db.showAvgIlvlPvP ~= false then
            local pvpSize = tonumber(self.db.avgIlvlPvPFontSize) or 10
            local pvpOffsetY = tonumber(self.db.avgIlvlPvPOffsetY) or -2
            pvpExtraHeight = math.max(0, pvpSize - 10) + math.max(0, -2 - pvpOffsetY)
        end
        startY = -(34 + ilvlSize + pvpExtraHeight + sectionSpacing)
        -- The styled PvP badge is taller than the plain PvP line.
        if statTokens and statTokens.pvp and ns.ArmoryStatStyle and self.StatsFrame.IlvlPvP:IsShown() then
            startY = startY - ns.ArmoryStatStyle.PVP_BADGE_EXTRA
        end
    end

    local totalHeight = self:LayoutStatRows(scrollChild, self.StatsFrame.Stats, statsList, {
        font = font, size = size, headerFont = headerFont, headerSize = headerSize, headerOutline = headerOutline,
        spacing = spacing, sectionSpacing = sectionSpacing, contentWidth = contentWidth,
        startY = startY, statTokens = statTokens,
    })

    self.StatsFrame.ScrollChild:SetHeight(totalHeight)

    local scrollFrame = self.StatsFrame.ScrollFrame
    local viewportHeight = tonumber(scrollFrame:GetHeight()) or 0
    local hasOverflow = totalHeight > (viewportHeight + 1)
    if scrollFrame.ScrollBar then
        scrollFrame.ScrollBar:SetShown(hasOverflow)
    end
    if not hasOverflow then
        scrollFrame:SetVerticalScroll(0)
    end
    -- The KUI text tabs live above the inset on Retail; on Forever they take the
    -- top of this panel and the bridge sets _ktScrollTop to keep the list under them.
    scrollFrame:ClearAllPoints()
    scrollFrame:SetPoint("TOPLEFT", 10, -(self.StatsFrame._ktScrollTop or 4))
    scrollFrame:SetPoint("BOTTOMRIGHT", hasOverflow and -20 or -4, 10)

end

-- The window's top-right corner: our gear and close X on matching KUI boxes, inside the frame.
-- ArmoryButtons.png was drawn in Photoshop (docs/art/armory_buttons.psd): the gear fills the
-- left half and the X the right half, white so they take the colour set here.
local CORNER_ICONS = ICON_PATH .. "ArmoryButtons.png"
local CORNER_SIZE = 20
local CORNER_INSET = 5
local CORNER_GLYPH = { gear = { 0, 0.5, 0, 1 }, close = { 0.5, 1, 0, 1 } }
AR.CORNER_ICONS = CORNER_ICONS

local function PaintCornerButton(btn, hovered)
    local glyph = btn._ktCornerGlyph
    if not glyph then return end
    if hovered then
        local r, g, b = GetArmoryAccentColor(1)
        glyph:SetVertexColor(r, g, b, 1)
        KT:AddBorder(btn, r, g, b, 1, 1)
    else
        glyph:SetVertexColor(0.84, 0.84, 0.88, 1)
        KT:AddBorder(btn, 0.25, 0.25, 0.3, 0.9, 1)
    end
end

-- Keeps the glyph's frame just above its button after the button's level moves.
local function RaiseCornerFace(btn)
    local face = btn and btn._ktCornerFace
    if face and face.SetFrameLevel then
        face:SetFrameStrata(btn.GetFrameStrata and btn:GetFrameStrata() or "DIALOG")
        face:SetFrameLevel((btn:GetFrameLevel() or 1) + 2)
    end
end

local function StyleCornerButton(btn, kind)
    btn:SetSize(CORNER_SIZE, CORNER_SIZE)
    if not btn._ktCornerGlyph then
        -- The glyph sits on a child frame: the Skins close-button pass strips
        -- (kills) every texture of the button itself, which left the X empty.
        local face = CreateFrame("Frame", nil, btn)
        face:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
        face:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 0, 0)
        btn._ktCornerFace = face
        local glyph = face:CreateTexture(nil, "OVERLAY", nil, 6)
        glyph:SetTexture(CORNER_ICONS)
        local c = CORNER_GLYPH[kind]
        glyph:SetTexCoord(c[1], c[2], c[3], c[4])
        glyph:SetPoint("CENTER")
        glyph:SetSize(CORNER_SIZE - 2, CORNER_SIZE - 2)
        btn._ktCornerGlyph = glyph
        btn:HookScript("OnEnter", function(self) PaintCornerButton(self, true) end)
        btn:HookScript("OnLeave", function(self) PaintCornerButton(self, false) end)
    end
    -- Our box replaces the Skins one: tell Skins this button is done.
    btn._ktCloseSkinned = true
    KT:AddBackdrop(btn, 0.04, 0.04, 0.05, 0.92)
    PaintCornerButton(btn, false)
    RaiseCornerFace(btn)
end

-- Blizzard's close button keeps its click; its art and the Skins box are hidden behind ours.
local function ClearCloseArt(button)
    for _, getter in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
        local tex = button[getter] and button[getter](button)
        if tex then tex:SetAlpha(0) end
    end
    if button.backdrop then button.backdrop:Hide() end
    if button._ktX then button._ktX:Hide() end
end

--- Put the close X in the frame's top-right corner and the gear to its left, both inside the
-- frame. Runs again whenever the window opens, after any skin that restyles the close button.
function AR:LayoutCornerButtons()
    local characterFrame = _G.CharacterFrame
    local btn = self.configBtn
    if not (characterFrame and btn) then return end
    if InCombatLockdown and InCombatLockdown() then return end
    local closeButton = characterFrame.CloseButton or _G.CharacterFrameCloseButton
    if closeButton and not (closeButton.IsProtected and closeButton:IsProtected()) then
        ClearCloseArt(closeButton)
        StyleCornerButton(closeButton, "close")
        closeButton:ClearAllPoints()
        closeButton:SetPoint("TOPRIGHT", characterFrame, "TOPRIGHT", -CORNER_INSET, -CORNER_INSET)
        closeButton:SetFrameStrata("DIALOG")
        closeButton:SetFrameLevel(characterFrame:GetFrameLevel() + 60)
        RaiseCornerFace(closeButton)
        btn:ClearAllPoints()
        btn:SetPoint("RIGHT", closeButton, "LEFT", -3, 0)
    else
        btn:ClearAllPoints()
        btn:SetPoint("TOPRIGHT", characterFrame, "TOPRIGHT", -(CORNER_INSET + CORNER_SIZE + 3), -CORNER_INSET)
    end
    btn:SetFrameStrata("DIALOG")
    btn:SetFrameLevel(characterFrame:GetFrameLevel() + 60)
    RaiseCornerFace(btn)
end

function AR:CreateConfigButton()
    if self.configBtn then return end
    local characterFrame = _G.CharacterFrame
    local parent = characterFrame or self.StatsFrame
    local btn = CreateFrame("Button", nil, parent)
    StyleCornerButton(btn, "gear")
    btn:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -(CORNER_INSET + CORNER_SIZE + 3), -CORNER_INSET)
    btn:SetScript("OnClick", function()
        AR:OpenOptionsPage()
    end)
    self.configBtn = btn
    self:LayoutCornerButtons()
    if characterFrame then
        characterFrame:HookScript("OnShow", function() AR:LayoutCornerButtons() end)
    end
end

-- Visual Style the Armory draws with: the rendered theme, or the per-theme
-- override picked on the Armory options page.
function AR:GetStyleKey()
    local vt = KT.VisualThemes
    return (vt and vt.ResolveModuleStyle and vt:ResolveModuleStyle(self.db)) or "kui"
end

function AR:Refresh()
    if InCombatLockdown and InCombatLockdown() then
        self._combatRefreshPending = true
        return
    end
    self.db = KT.db.profile.armory
    EnsureArmoryColorDefaults(self.db)
    if _G.CharacterFrame then _G.CharacterFrame:SetScale(self.db.scale) end

    if _G.CharacterFramePortrait then
        if self.db.showPortrait then
            _G.CharacterFramePortrait:Show()
            SetPortraitTexture(_G.CharacterFramePortrait, "player")
        else
            _G.CharacterFramePortrait:Hide()
        end
    end

    self:UpdateBackground()
    if self.Header then self:UpdateHeader() end
    self:PlaceBackgroundButton()

    -- Forever can keep PaperDollFrame visible while CharacterFrame itself
    -- reports hidden. Use either frame so the stats rows are populated.
    local characterShown = _G.CharacterFrame and _G.CharacterFrame.IsShown and _G.CharacterFrame:IsShown()
    local paperDollShown = _G.PaperDollFrame and _G.PaperDollFrame.IsShown and _G.PaperDollFrame:IsShown()
    if characterShown or paperDollShown then
        self:UpdateEquippedSlots()
        self:UpdateMyStats()
        if self.StatsFrame and self.StatsFrame.ScrollFrame then
            self.StatsFrame.ScrollFrame:SetVerticalScroll(0)
        end
    end
end
