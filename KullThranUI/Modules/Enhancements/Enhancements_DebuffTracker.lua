local _, ns = ...
local KT = ns.KT or _G.KT
local Mod = ns.Enhancements or KT:GetModule("Enhancements", true)
if not Mod then return end

-- Shows which important raid debuffs (whoever applies them) a hostile target is
-- MISSING.
--
-- Aura reads on enemies are restricted (combat, encounters, challenge mode, PvP):
-- the queries then return nothing, which cannot be told apart from "not there".
-- Every icon therefore has three states:
--   present  readable now, or an aura identified before the restriction that is
--            still alive (checked by instance ID, which is never secret);
--   missing  readable now and not on the target;
--   unknown  restricted and not identified: shown as "?", never as missing.
-- And a fourth when the debuff itself is not there but its equivalent is:
--   covered  dimmed, without the warning glow, with the other one's icon on it.

local DEFAULT_POSITION = { point = "CENTER", relativePoint = "CENTER", x = 270, y = -278 }
local MAX_ICONS = 24

-- The important RAID debuffs, whoever applies them. `ids` are the debuff's spell
-- IDs on WoW Forever, one per rank. The target is matched by localized name, and
-- most ranks share one, but the rogue poisons do not ("Deadly Poison IV"), so every
-- different name in the list is looked up.
--   classes  classes able to apply it: with the group filter on, an entry only
--            shows when one of them is in your group.
--   own      it only raises the damage of whoever applied it (that is what these
--            spells do on Forever), so only that class sees it, and only its own.
--   optional listed, but off until you turn it on. The number is the list version
--            that brought it or switched it off.
--   same     the debuff that does the same and does not add to it: with one on the
--            target, the other is covered.
--   stacks   how many applications it needs; fewer show in amber.
-- Entries the client does not know are skipped.
local RAID_ENTRIES = {
    { key = "sunder",       ids = { 7386, 7405, 8380, 11596, 11597 }, classes = { WARRIOR = true }, same = "expose", stacks = 5 },
    { key = "expose",       ids = { 8647, 8649, 8650, 11197, 11198 }, classes = { ROGUE = true }, same = "sunder" },
    { key = "faerie",       ids = { 770, 778, 9749, 9907 }, classes = { DRUID = true } },
    { key = "recklessness", ids = { 704, 7658, 7659, 11717 }, classes = { WARLOCK = true } },
    -- Forever has its own Curse of the Elements (every school); 1490 is not in the client.
    { key = "elements",     ids = { 440892, 1311676, 1311677, 1311680 }, classes = { WARLOCK = true } },
    { key = "weakness",     ids = { 702, 1108, 6205, 7646, 11707, 11708 }, classes = { WARLOCK = true }, optional = 1 },
    { key = "tongues",      ids = { 1714, 11719 }, classes = { WARLOCK = true }, optional = 1 },
    { key = "huntersmark",  ids = { 1130, 14323, 14324, 14325 }, classes = { HUNTER = true } },
    { key = "scorpid",      ids = { 3043 }, classes = { HUNTER = true }, optional = 1 },
    { key = "wisdom",       ids = { 20186, 20354, 20355 }, classes = { PALADIN = true } },
    { key = "light",        ids = { 20185, 20344, 20345, 20346 }, classes = { PALADIN = true } },
    { key = "crusader",     ids = { 21183, 20188, 20300, 20301, 20302, 20303 }, classes = { PALADIN = true } },
    { key = "firevuln",     ids = { 22959 }, classes = { MAGE = true }, own = true },
    { key = "shadowweaving", ids = { 15258 }, classes = { PRIEST = true }, own = true, optional = 1 },
    { key = "shadowvuln",   ids = { 17794 }, classes = { WARLOCK = true }, own = true, optional = 1 },
    { key = "demoshout",    ids = { 1160, 6190, 11554, 11555, 11556 }, classes = { WARRIOR = true }, same = "demoroar" },
    { key = "demoroar",     ids = { 99, 1735, 9490, 9747, 9898 }, classes = { DRUID = true }, same = "demoshout" },
    { key = "insectswarm",  ids = { 5570, 24974, 24975, 24976, 24977 }, classes = { DRUID = true }, optional = 1 },
    { key = "thunderclap",  ids = { 6343, 8198, 8204, 8205, 11580, 11581 }, classes = { WARRIOR = true } },
    { key = "deadlypoison", ids = { 2818, 2819, 11353, 11354, 25349 }, classes = { ROGUE = true }, optional = 2 },
    { key = "woundpoison",  ids = { 13218, 13222, 13223, 13224 }, classes = { ROGUE = true }, optional = 2 },
    { key = "mindpoison",   ids = { 5760, 8692, 11398 }, classes = { ROGUE = true }, optional = 2 },
    { key = "cripplepoison", ids = { 3409, 11201 }, classes = { ROGUE = true }, optional = 2 },
}
Mod.DebuffTrackerRaidEntries = RAID_ENTRIES
-- 2: the rogue poisons start switched off.
local LIST_VERSION = 2

local container, events, testing, testTimer
local icons = {}
local known = {} -- [entry.key] = aura instance ID identified while readable
Mod.debuffTrackerIcons = icons
local updateQueued

local function L(text)
    local locale = KT.GetLocale and KT:GetLocale()
    local value = locale and locale[text]
    return type(value) == "string" and value ~= "" and value or text
end

local function IsSecret(value)
    if value == nil or not issecretvalue then return false end
    local ok, secret = pcall(issecretvalue, value)
    return ok and secret == true
end

local function Config()
    local db = Mod:GetDB()
    db.debuffTracker = db.debuffTracker or {}
    local c = db.debuffTracker
    if c.iconSize == nil then c.iconSize = 30 end
    if c.spacing == nil then c.spacing = 2 end
    if c.scale == nil then c.scale = 1 end
    if c.growth == nil then c.growth = "RIGHT" end
    if c.showTimers == nil then c.showTimers = true end
    if c.glowMissing == nil then c.glowMissing = true end
    if c.missingAlpha == nil then c.missingAlpha = 0.5 end
    if c.groupOnly == nil then c.groupOnly = true end
    c.hidden = c.hidden or {}
    c.custom = c.custom or {}
    -- Optional debuffs are switched off once per profile, and only those nobody has
    -- touched: hidden is true once switched off and false once switched on.
    local version = tonumber(c.listVersion) or 0
    if version < LIST_VERSION then
        for _, def in ipairs(RAID_ENTRIES) do
            if def.optional and version < def.optional and c.hidden[def.key] == nil then
                c.hidden[def.key] = true
            end
        end
        c.listVersion = LIST_VERSION
    end
    return c
end

local function SpellName(id)
    if not id then return nil end
    if C_Spell and C_Spell.GetSpellName then
        local ok, name = pcall(C_Spell.GetSpellName, id)
        if ok and type(name) == "string" and name ~= "" then return name end
    end
    if GetSpellInfo then
        local ok, name = pcall(GetSpellInfo, id)
        if ok and type(name) == "string" and name ~= "" then return name end
    end
end

local function SpellTexture(id, fallback)
    if id and C_Spell and C_Spell.GetSpellTexture then
        local ok, texture = pcall(C_Spell.GetSpellTexture, id)
        if ok and texture then return texture end
    end
    return fallback or 134400
end

-- The different names a debuff has across its ranks, plus the first rank the client
-- knows. Remembered per entry: names do not change during a session.
local function ResolveEntry(def)
    if def.names then return def.names, def.spellID end
    local names, seen, spellID = {}, {}, nil
    for _, id in ipairs(def.ids) do
        local name = SpellName(id)
        if name then
            spellID = spellID or id
            if not seen[name] then
                seen[name] = true
                names[#names + 1] = name
            end
        end
    end
    if spellID then def.names, def.spellID = names, spellID end
    return names, spellID
end

-- The raid list the client knows about, then your own additions.
function Mod:GetDebuffTrackerEntries()
    local config = Config()
    local list = {}
    local _, playerClass = UnitClass("player")
    for _, def in ipairs(RAID_ENTRIES) do
        local names, spellID = ResolveEntry(def)
        -- Personal debuffs mean nothing to any other class: not tracked, not listed.
        if spellID and (not def.own or def.classes[playerClass]) then
            list[#list + 1] = {
                key = def.key, name = names[1], names = names, spellID = spellID, ids = def.ids,
                classes = def.classes, own = def.own, same = def.same, stacks = def.stacks,
                icon = SpellTexture(spellID), enabled = config.hidden[def.key] ~= true,
            }
        end
    end
    for index, custom in ipairs(config.custom) do
        local name = custom.id and SpellName(custom.id) or custom.name
        if type(name) == "string" and name ~= "" then
            list[#list + 1] = {
                key = "custom" .. index, name = name, spellID = custom.id, custom = true,
                icon = SpellTexture(custom.id), enabled = true,
            }
        end
    end
    return list
end

function Mod:AddDebuffTrackerCustom(text)
    text = type(text) == "string" and strtrim(text) or ""
    if text == "" then return false end
    local config = Config()
    if #config.custom >= 6 then return false end
    local id = tonumber(text)
    local name = id and SpellName(id) or text
    if not name then return false end
    for _, custom in ipairs(config.custom) do
        if (custom.id and custom.id == id) or (not custom.id and custom.name == name) then return false end
    end
    config.custom[#config.custom + 1] = { id = id, name = (not id) and name or nil }
    self:RefreshDebuffTracker()
    return true
end

function Mod:ClearDebuffTrackerCustom()
    Config().custom = {}
    self:RefreshDebuffTracker()
end

local function GroupClasses()
    local set = {}
    local _, own = UnitClass("player")
    if own then set[own] = true end
    local prefix, count
    if IsInRaid and IsInRaid() then prefix, count = "raid", GetNumGroupMembers()
    elseif IsInGroup and IsInGroup() then prefix, count = "party", GetNumSubgroupMembers() end
    for index = 1, count or 0 do
        local unit = prefix .. index
        if UnitExists(unit) then
            local _, class = UnitClass(unit)
            if class and not IsSecret(class) then set[class] = true end
        end
    end
    return set
end

-- True while aura queries about this spell would return secret values.
local function AuraSecretNow(entry)
    if not C_Secrets then return false end
    if entry.spellID and C_Secrets.ShouldSpellAuraBeSecret then
        local checked
        for _, id in ipairs(entry.ids or { entry.spellID }) do
            local ok, value = pcall(C_Secrets.ShouldSpellAuraBeSecret, id)
            if ok and value == true then return true end
            checked = checked or ok
        end
        if checked then return false end
    end
    if C_Secrets.ShouldAurasBeSecret then
        local ok, value = pcall(C_Secrets.ShouldAurasBeSecret)
        if ok then return value == true end
    end
    return false
end

local function ReadAura(name, own)
    local filter = own and "HARMFUL|PLAYER" or "HARMFUL"
    if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
        local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, "target", name, filter)
        if ok then return aura end
        return nil
    end
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        for index = 1, 40 do
            local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "target", index, filter)
            if not ok or not aura then return nil end
            if not IsSecret(aura.name) and aura.name == name then return aura end
        end
    end
end

-- Returns state, aura (when readable) and the aura instance ID (when known).
local function Evaluate(entry)
    if AuraSecretNow(entry) then
        local id = known[entry.key]
        if id and C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID then
            local ok, data = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, "target", id)
            if ok and type(data) ~= "nil" then return "present", nil, id end
        end
        known[entry.key] = nil
        return "unknown"
    end
    local aura
    for _, name in ipairs(entry.names or { entry.name }) do
        aura = ReadAura(name, entry.own)
        if aura then break end
    end
    if aura then
        known[entry.key] = aura.auraInstanceID
        return "present", aura, aura.auraInstanceID
    end
    known[entry.key] = nil
    return "missing"
end

-- Evaluate, or "covered" and the debuff that does the same when only that one is
-- on the target. `byKey` holds every entry, also those hidden or filtered: whoever
-- put it there, it covers this one.
local function EvaluateCovered(entry, byKey)
    local state, aura, instanceID = Evaluate(entry)
    local other = state ~= "present" and entry.same and byKey[entry.same]
    if other and Evaluate(other) == "present" then return "covered", nil, nil, other end
    return state, aura, instanceID
end

-- Applications when they can be read and are too few. Hidden ones never warn.
local function LowStacks(entry, aura)
    if not entry.stacks or not aura or IsSecret(aura.applications) then return nil end
    local count = math.max(1, tonumber(aura.applications) or 1)
    return count < entry.stacks and count or nil
end

local function ShowTooltip(icon)
    if not icon.note or not GameTooltip then return end
    GameTooltip:SetOwner(icon, "ANCHOR_RIGHT")
    GameTooltip:SetText(icon.noteTitle or "")
    GameTooltip:AddLine(icon.note, 1, 1, 1)
    GameTooltip:Show()
end

local function HideTooltip(icon)
    if GameTooltip and GameTooltip:IsOwned(icon) then GameTooltip:Hide() end
end

-- Only the icons with something to say take the mouse, and never its clicks.
local function SetNote(icon, entry, note)
    if icon.note == note and icon.noteTitle == entry.name then return end
    icon.note, icon.noteTitle = note, entry.name
    icon:SetMouseMotionEnabled(note ~= nil)
    if not note then HideTooltip(icon) end
end

local function BuildIcon(parent)
    local icon = CreateFrame("Frame", nil, parent)
    icon.border = icon:CreateTexture(nil, "BACKGROUND")
    icon.border:SetAllPoints()
    icon.border:SetColorTexture(0, 0, 0, 1)
    icon.tex = icon:CreateTexture(nil, "ARTWORK")
    icon.tex:SetPoint("TOPLEFT", 1, -1)
    icon.tex:SetPoint("BOTTOMRIGHT", -1, 1)
    icon.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    icon.cooldown = CreateFrame("Cooldown", nil, icon, "CooldownFrameTemplate")
    icon.cooldown:SetAllPoints(icon.tex)
    icon.cooldown:SetDrawEdge(false)
    icon.glow = icon:CreateTexture(nil, "OVERLAY")
    icon.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    icon.glow:SetBlendMode("ADD")
    icon.glow:SetVertexColor(0.9, 0.05, 0.05, 1)
    icon.glow:SetPoint("CENTER")
    icon.glow:Hide()
    icon.pulse = icon.glow:CreateAnimationGroup()
    icon.pulse:SetLooping("BOUNCE")
    local alpha = icon.pulse:CreateAnimation("Alpha")
    alpha:SetFromAlpha(1)
    alpha:SetToAlpha(0.25)
    alpha:SetDuration(0.6)
    -- A font string needs its font before any SetText, so set it at creation.
    local font = KT.FONT_PATH or "Fonts\\FRIZQT__.TTF"
    icon.count = icon:CreateFontString(nil, "OVERLAY")
    icon.count:SetFont(font, 12, "OUTLINE")
    icon.count:SetPoint("BOTTOMRIGHT", -1, 1)
    icon.unknown = icon:CreateFontString(nil, "OVERLAY")
    icon.unknown:SetFont(font, 16, "OUTLINE")
    icon.unknown:SetPoint("CENTER", 0, 0)
    icon.unknown:SetText("?")
    icon.unknown:Hide()
    -- The debuff that covers this one, on its top left corner.
    icon.cover = icon:CreateTexture(nil, "OVERLAY", nil, 2)
    icon.cover:SetPoint("TOPLEFT", 1, -1)
    icon.cover:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    icon.cover:Hide()
    icon.coverEdge = icon:CreateTexture(nil, "OVERLAY", nil, 1)
    icon.coverEdge:SetColorTexture(0, 0, 0, 1)
    icon.coverEdge:SetPoint("TOPLEFT", icon.cover, "TOPLEFT", -1, 1)
    icon.coverEdge:SetPoint("BOTTOMRIGHT", icon.cover, "BOTTOMRIGHT", 1, -1)
    icon.coverEdge:Hide()
    icon:EnableMouse(false)
    icon:SetScript("OnEnter", ShowTooltip)
    icon:SetScript("OnLeave", HideTooltip)
    icon:SetMouseClickEnabled(false)
    icon:SetMouseMotionEnabled(false)
    return icon
end

local function Build()
    if container then return container end
    container = CreateFrame("Frame", "KullThranUIForeverDebuffTracker", UIParent)
    container:SetFrameStrata("MEDIUM")
    container:SetSize(30, 30)
    container:Hide()
    Mod.debuffTrackerFrame = container
    return container
end

local function StyleIcon(icon, config)
    local size = config.iconSize
    icon:SetSize(size, size)
    icon.glow:SetSize(size * 1.7, size * 1.7)
    icon.cover:SetSize(size * 0.45, size * 0.45)
    local font = KT.FONT_PATH or "Fonts\\FRIZQT__.TTF"
    if not icon.count:SetFont(font, math.max(9, math.floor(size * 0.42)), "OUTLINE") then
        icon.count:SetFont("Fonts\\FRIZQT__.TTF", math.max(9, math.floor(size * 0.42)), "OUTLINE")
    end
    if not icon.unknown:SetFont(font, math.max(12, math.floor(size * 0.6)), "OUTLINE") then
        icon.unknown:SetFont("Fonts\\FRIZQT__.TTF", math.max(12, math.floor(size * 0.6)), "OUTLINE")
    end
    icon.cooldown:SetHideCountdownNumbers(not config.showTimers)
end

local function SetCooldown(icon, aura, instanceID)
    local cooldown = icon.cooldown
    if aura and not IsSecret(aura.expirationTime) and not IsSecret(aura.duration)
        and aura.duration and aura.duration > 0 and aura.expirationTime then
        cooldown:SetCooldown(aura.expirationTime - aura.duration, aura.duration)
        return
    end
    if instanceID and C_UnitAuras and C_UnitAuras.GetAuraDuration and cooldown.SetCooldownFromDurationObject then
        local ok, duration = pcall(C_UnitAuras.GetAuraDuration, "target", instanceID)
        if ok and duration then
            if pcall(cooldown.SetCooldownFromDurationObject, cooldown, duration) then return end
        end
    end
    cooldown:Clear()
end

local function SetCount(icon, aura, instanceID)
    local text
    if aura and not IsSecret(aura.applications) then
        if aura.applications and aura.applications > 1 then text = tostring(aura.applications) end
    elseif instanceID and C_UnitAuras and C_UnitAuras.GetAuraApplicationDisplayCount then
        local ok, value = pcall(C_UnitAuras.GetAuraApplicationDisplayCount, "target", instanceID, 2)
        -- The count can be a secret string: hand it to the font string without testing it.
        if ok and pcall(icon.count.SetText, icon.count, value) then return end
    end
    icon.count:SetText(text or "")
end

local function Render(icon, entry, state, aura, instanceID, config, other)
    icon.tex:SetTexture(entry.icon)
    StyleIcon(icon, config)
    icon.glow:Hide()
    icon.pulse:Stop()
    icon.unknown:Hide()
    icon.cover:Hide()
    icon.coverEdge:Hide()
    icon.count:SetTextColor(1, 1, 1)
    local note
    if state == "present" then
        icon.tex:SetDesaturated(false)
        icon:SetAlpha(1)
        SetCooldown(icon, aura, instanceID)
        SetCount(icon, aura, instanceID)
        local count = LowStacks(entry, aura)
        if count then
            note = L("%d of %d stacks"):format(count, entry.stacks)
            icon.count:SetText(tostring(count))
            icon.count:SetTextColor(1, 0.65, 0.1)
            if config.glowMissing then
                icon.glow:SetVertexColor(1, 0.65, 0.1, 1)
                icon.glow:Show()
                icon.pulse:Play()
            end
        end
    elseif state == "covered" then
        note = L("Covered by %s"):format(other.name)
        icon.tex:SetDesaturated(true)
        icon:SetAlpha(0.7)
        icon.cooldown:Clear()
        icon.count:SetText("")
        icon.cover:SetTexture(other.icon)
        icon.cover:Show()
        icon.coverEdge:Show()
    elseif state == "idle" then
        icon.tex:SetDesaturated(true)
        icon:SetAlpha(math.min(0.4, config.missingAlpha))
        icon.cooldown:Clear()
        icon.count:SetText("")
    elseif state == "missing" then
        icon.tex:SetDesaturated(true)
        icon:SetAlpha(config.missingAlpha)
        icon.cooldown:Clear()
        icon.count:SetText("")
        if config.glowMissing then
            icon.glow:SetVertexColor(0.9, 0.05, 0.05, 1)
            icon.glow:Show()
            icon.pulse:Play()
        end
    else
        icon.tex:SetDesaturated(true)
        icon:SetAlpha(0.7)
        icon.cooldown:Clear()
        icon.count:SetText("")
        icon.unknown:Show()
    end
    SetNote(icon, entry, note)
end

local function Layout(shown, config)
    local size, gap = config.iconSize, config.spacing
    local horizontal = config.growth == "RIGHT" or config.growth == "LEFT"
    local count = math.max(1, shown)
    local total = count * size + (count - 1) * gap
    container:SetSize(horizontal and total or size, horizontal and size or total)
    local index = 0
    for _, icon in ipairs(icons) do
        if icon:IsShown() then
            icon:ClearAllPoints()
            local offset = index * (size + gap)
            if config.growth == "RIGHT" then icon:SetPoint("LEFT", container, "LEFT", offset, 0)
            elseif config.growth == "LEFT" then icon:SetPoint("RIGHT", container, "RIGHT", -offset, 0)
            elseif config.growth == "DOWN" then icon:SetPoint("TOP", container, "TOP", 0, -offset)
            else icon:SetPoint("BOTTOM", container, "BOTTOM", 0, offset) end
            index = index + 1
        end
    end
end

local function TargetUsable()
    if not UnitExists("target") then return false end
    local attackable = UnitCanAttack("player", "target")
    if IsSecret(attackable) or not attackable then return false end
    local dead = UnitIsDeadOrGhost("target")
    return not IsSecret(dead) and not dead
end

local TEST_STATES = { "present", "missing", "unknown" }

local function Update()
    updateQueued = nil
    if not container then return end
    local config = Config()
    if not config.enabled and not testing then
        container:Hide()
        return
    end
    local entries = Mod:GetDebuffTrackerEntries()
    local active, byKey, onScreen = {}, {}, {}
    -- The tracker stays on screen even without a usable target: the icons are
    -- then shown idle (dimmed) so the layout never disappears and reappears.
    local hasTarget = TargetUsable()
    local classes = config.groupOnly and GroupClasses() or nil
    for _, entry in ipairs(entries) do
        byKey[entry.key] = entry
        local provided = true
        if classes and entry.classes then
            provided = false
            for class in pairs(entry.classes) do
                if classes[class] then provided = true end
            end
        end
        if entry.enabled and provided then active[#active + 1] = entry end
    end
    local shown = 0
    for index = 1, math.min(#active, MAX_ICONS) do
        local entry = active[index]
        icons[index] = icons[index] or BuildIcon(container)
        local icon = icons[index]
        icon:Show()
        shown = shown + 1
        if testing then
            local state, aura = TEST_STATES[(index - 1) % 3 + 1], nil
            local other = entry.same and onScreen[entry.same]
            if entry.stacks then
                state, aura = "present", { applications = entry.stacks - 2 }
            elseif other then
                state = "covered"
            end
            Render(icon, entry, state, aura, nil, config, other)
            if state == "present" then icon.cooldown:SetCooldown(GetTime(), 30) end
            onScreen[entry.key] = entry
        elseif hasTarget then
            local state, aura, instanceID, other = EvaluateCovered(entry, byKey)
            Render(icon, entry, state, aura, instanceID, config, other)
        else
            Render(icon, entry, "idle", nil, nil, config)
        end
    end
    for index = shown + 1, #icons do icons[index]:Hide() end
    Layout(shown, config)
    container:SetShown(shown > 0)
end

local function QueueUpdate()
    if updateQueued then return end
    updateQueued = true
    if C_Timer and C_Timer.After then C_Timer.After(0, Update) else Update() end
end

function Mod:ApplyDebuffTrackerPosition()
    local frame = Build()
    local um = KT:GetModule("UnlockMode", true)
    if um and um.pendingPositions and um.pendingPositions.ENH_DEBUFF_TRACKER then return end
    local edit = KT.db.profile.editMode
    local p = edit and edit.frames and edit.frames.ENH_DEBUFF_TRACKER or Config().position or DEFAULT_POSITION
    frame:ClearAllPoints()
    frame:SetPoint(p.point or "CENTER", UIParent, p.relativePoint or p.point or "CENTER", p.x or 0, p.y or 0)
    frame:SetScale(Config().scale)
end

function Mod:RegisterDebuffTrackerMover()
    if self.debuffTrackerMoverRegistered then return end
    self.debuffTrackerMoverRegistered = true
    KT:RegisterMovableElements({{
        key = "ENH_DEBUFF_TRACKER", label = L("Debuff Tracker"), group = "Enhancements",
        getFrame = Build, getSize = function() local f = Build(); return f:GetWidth(), f:GetHeight() end,
        isHidden = function() return false end,
        loadPosition = function() return Config().position or DEFAULT_POSITION end,
        clearPosition = function(key)
            local e = KT.db and KT.db.profile and KT.db.profile.enhancements
            if type(e) == "table" and type(e.debuffTracker) == "table" then e.debuffTracker.position = nil end
        end,
        savePosition = function(_, point, relativePoint, x, y)
            local p = { point = point, relativePoint = relativePoint, x = x, y = y }
            Config().position = p
            KT.db.profile.editMode = KT.db.profile.editMode or { frames = {} }
            KT.db.profile.editMode.frames = KT.db.profile.editMode.frames or {}
            KT.db.profile.editMode.frames.ENH_DEBUFF_TRACKER = p
        end,
        applyPosition = function() Mod:ApplyDebuffTrackerPosition() end,
        applyPendingPosition = function(_, p)
            local f = Build()
            f:ClearAllPoints()
            f:SetPoint(p.point, UIParent, p.relativePoint or p.point, p.x, p.y)
        end,
    }})
end

function Mod:InitializeDebuffTracker()
    if self.debuffTrackerInitialized then return end
    self.debuffTrackerInitialized = true
    Build()
    events = CreateFrame("Frame")
    for _, event in ipairs({ "PLAYER_TARGET_CHANGED", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD",
        "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ADDON_RESTRICTION_STATE_CHANGED", "UNIT_FLAGS" }) do
        pcall(events.RegisterEvent, events, event)
    end
    pcall(events.RegisterUnitEvent, events, "UNIT_AURA", "target")
    events:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_TARGET_CHANGED" then
            wipe(known)
        end
        QueueUpdate()
    end)
    -- Restriction states can flip without any aura event: re-check twice a second.
    local elapsed = 0
    container:SetScript("OnUpdate", function(_, step)
        elapsed = elapsed + step
        if elapsed < 0.5 then return end
        elapsed = 0
        if not testing and container:IsShown() then Update() end
    end)
    self:RegisterDebuffTrackerMover()
    self:ApplyDebuffTrackerPosition()
    QueueUpdate()
end

function Mod:RefreshDebuffTracker()
    local config = Config()
    if config.enabled and not self.debuffTrackerInitialized then
        self:InitializeDebuffTracker()
    end
    if not container then return end
    self:ApplyDebuffTrackerPosition()
    -- Icons are rebuilt from the saved settings; the entry list may have changed.
    Update()
end

function Mod:RunDebuffTrackerTest()
    if not self.debuffTrackerInitialized then self:InitializeDebuffTracker() end
    testing = true
    if testTimer and testTimer.Cancel then testTimer:Cancel() end
    if C_Timer and C_Timer.NewTimer then
        testTimer = C_Timer.NewTimer(25, function() Mod:StopDebuffTrackerTest() end)
    end
    self:ApplyDebuffTrackerPosition()
    Update()
end

function Mod:StopDebuffTrackerTest()
    testing = false
    if testTimer and testTimer.Cancel then testTimer:Cancel() end
    testTimer = nil
    Update()
end

local SECRECY = { [0] = "NeverSecret", [1] = "AlwaysSecret", [2] = "ContextuallySecret" }
KT:RegisterChatCommand("ktdebuffs", function(message)
    local command = (message or ""):lower():match("^%s*(%S*)")
    if command == "test" then
        Mod:RunDebuffTrackerTest()
    elseif command == "stop" then
        Mod:StopDebuffTrackerTest()
    elseif command == "diag" then
        local restricted = C_Secrets and C_Secrets.HasSecretRestrictions and C_Secrets.HasSecretRestrictions()
        local aurasSecret = C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()
        KT:Print(string.format(L("Debuff Tracker: restrictions %s, auras secret now %s"),
            tostring(restricted), tostring(aurasSecret)))
        for _, entry in ipairs(Mod:GetDebuffTrackerEntries()) do
            local level = "?"
            if entry.spellID and C_Secrets and C_Secrets.GetSpellAuraSecrecy then
                local ok, value = pcall(C_Secrets.GetSpellAuraSecrecy, entry.spellID)
                if ok then level = SECRECY[value] or tostring(value) end
            end
            KT:Print(string.format(L("Debuff Tracker: %s (%s) secrecy %s, secret now %s"),
                entry.name, tostring(entry.spellID or "-"), level, tostring(AuraSecretNow(entry))))
        end
    else
        KT:Print(L("Debuff Tracker commands: /ktdebuffs test | stop | diag"))
    end
end)
