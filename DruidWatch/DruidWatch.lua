local name, Watch = ...
local _, class = UnitClass("player")
if class ~= "DRUID" then return end
Watch.enabled = true

local secret = issecretvalue or function() return false end
local function plain(value)
    if not secret(value) then return value end
end
local function safe(fn, ...)
    if not fn then return end
    local ok, a, b, c, d, e, f, g = pcall(fn, ...)
    if ok then return plain(a), plain(b), plain(c), plain(d), plain(e), plain(f), plain(g) end
end

Watch.icon = "Interface\\Icons\\Spell_Nature_Regeneration"
Watch.iconSizes = {24, 32, 40, 44, 48, 56, 64, 72, 80}
Watch.contexts = {
    {"world", "Open world"}, {"party", "Dungeon"}, {"raid", "Raid"}, {"pvp", "PvP"},
}
local defaults = {
    world = 0, party = 0, raid = 0, pvp = 0, combatForm = 0,
    mark = true, thorns = false, combatOnly = false, hideMounted = true,
    sound = false, iconSize = 44, x = 0, y = 160,
}
local db, unlocked, preview, current
local dismissed = {}
local buffKeys = { [1126] = 1126, [21849] = 1126, [467] = 467 }
local known = {}
local function spellName(id)
    return safe(C_Spell.GetSpellName, id)
end

local function refreshSpells()
    local learned = {}
    local bank = Enum.SpellBookSpellBank.Player
    for line = 1, safe(C_SpellBook.GetNumSpellBookSkillLines) or 0 do
        local skill = safe(C_SpellBook.GetSpellBookSkillLineInfo, line)
        if skill then
            for slot = skill.itemIndexOffset + 1, skill.itemIndexOffset + skill.numSpellBookItems do
                local label = safe(C_SpellBook.GetSpellBookItemName, slot, bank)
                if label then learned[label] = true end
            end
        end
    end
    for _, id in ipairs({1126, 21849, 467, 5487, 9634, 768, 24858, 783, 1066}) do
        known[id] = learned[spellName(id)] or safe(C_SpellBook.IsSpellKnown, id)
            or safe(IsPlayerSpell, id) or safe(IsSpellKnown, id)
    end
end

local function ping(enabled)
    if enabled then PlaySound(SOUNDKIT.RAID_WARNING or 8959, "Master") end
end

local hud = CreateFrame("Frame", nil, UIParent)
hud:SetSize(defaults.iconSize, defaults.iconSize)
hud:SetFrameStrata("HIGH")
hud:SetClampedToScreen(true)
hud:SetMovable(true)
hud:RegisterForDrag("LeftButton")
local icon = hud:CreateTexture(nil, "ARTWORK")
icon:SetAllPoints()
local function createAlertGlow(parent)
    local ok, glow = pcall(CreateFrame, "Frame", nil, parent, "ActionButtonSpellAlertTemplate")
    if not ok or not glow then return end
    glow:Hide()
    if not glow.ProcStartAnim or not glow.ProcLoop then return end
    glow:SetPoint("CENTER", parent, "CENTER")
    return glow
end

local proc = createAlertGlow(hud)
local pulse
if not proc then
    pulse = icon:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local fade = pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.65)
    fade:SetDuration(0.65)
end

local function animateAlert(show)
    if proc then
        if show and not proc:IsShown() then
            proc:Show()
            proc.ProcStartAnim:Play()
        elseif not show and proc:IsShown() then
            proc:Hide()
            proc.ProcStartAnim:Stop()
            proc.ProcLoop:Stop()
        end
    elseif show then
        if not pulse:IsPlaying() then pulse:Play() end
    else
        pulse:Stop()
    end
end

hud:Hide()

local function placeHUD()
    hud:ClearAllPoints()
    hud:SetPoint("CENTER", UIParent, "CENTER", db.x, db.y)
end
hud:SetScript("OnDragStart", function(self)
    if unlocked then self:StartMoving() end
end)
hud:SetScript("OnDragStop", function(self)
    if not unlocked then return end
    self:StopMovingOrSizing()
    local x, y = self:GetCenter()
    local cx, cy = UIParent:GetCenter()
    if x and cx then db.x, db.y = x - cx, y - cy end
    placeHUD()
end)
local function render()
    local id = preview or current
    local texture = unlocked and Watch.icon or (id and (safe(C_Spell.GetSpellTexture, id) or Watch.icon))
    if texture then icon:SetTexture(texture) end
    hud:SetShown(not not texture)
    hud:EnableMouse(unlocked or (not preview and buffKeys[current] ~= nil))
    animateAlert(not not texture)
end


function Watch.SetIconSize()
    local size = db.iconSize
    hud:SetSize(size, size)
    if proc then proc:SetSize(size * 1.4, size * 1.4) end
end

function Watch.ToggleMove()
    unlocked = not unlocked
    if not unlocked then hud:StopMovingOrSizing() end
    render()
    return unlocked
end
function Watch.ResetPosition()
    db.x, db.y = defaults.x, defaults.y
    placeHUD()
end

local capitalMaps = {
    [1453] = true, -- Stormwind
    [1454] = true, -- Orgrimmar
    [1455] = true, -- Ironforge
    [1456] = true, -- Thunder Bluff
    [1457] = true, -- Darnassus
    [1458] = true, -- Undercity
}

function Watch.Context()
    local _, kind = IsInInstance()
    if kind == "arena" or kind == "pvp" then return "pvp" end
    if kind == "raid" or kind == "party" then return kind end
    local mapID = safe(C_Map.GetBestMapForUnit, "player")
    if capitalMaps[mapID] then return "capital" end
    if IsResting() then return "inn" end
    return "world"
end

local function missingForm(context)
    local combat = InCombatLockdown()
    if db.combatOnly and not combat then return end
    local id = combat and db.combatForm ~= 0 and db.combatForm or db[context]
    if id == 5487 and known[9634] then id = 9634 end
    if not known[id] then return end
    local index = safe(GetShapeshiftForm)
    if not index then return end
    if index > 0 then
        local _, _, _, active = safe(GetShapeshiftFormInfo, index)
        if not active or active == id then return end
        if id == 9634 and active == 5487 then return end
    end
    return id
end

-- A restricted query cannot confirm that a buff is missing.
local function hasNamedAura(id)
    local label = spellName(id)
    if not label then return end
    local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", label, "HELPFUL")
    if ok and not secret(aura) then return aura ~= nil end
end

-- A name lookup can return nil for an active aura in combat.
local function confirmedMissing(id, alternate)
    if hasNamedAura(id) ~= false or (alternate and hasNamedAura(alternate) ~= false) then return false end
    if C_Secrets and (safe(C_Secrets.ShouldSpellAuraBeSecret, id)
        or (alternate and safe(C_Secrets.ShouldSpellAuraBeSecret, alternate))) then return false end
    if not InCombatLockdown() then return true end

    local buffs = safe(C_UnitAuras.GetUnitAuras, "player", "HELPFUL")
    if type(buffs) ~= "table" then return false end
    local primary, other = spellName(id), alternate and spellName(alternate)
    for _, value in ipairs(buffs) do
        local aura = plain(value)
        local label = aura and plain(aura.name)
        if not label or label == primary or label == other then return false end
        local spell = plain(aura.spellId)
        if spell == id or (alternate and spell == alternate) then return false end
    end
    return true
end

local function missingBuff(includeDismissed)
    if db.mark and (includeDismissed or not dismissed[1126])
        and (known[1126] or known[21849]) and confirmedMissing(1126, 21849) then
        return known[1126] and 1126 or 21849
    end
    if db.thorns and (includeDismissed or not dismissed[467]) and known[467] and confirmedMissing(467) then return 467 end
end

local function update()
    -- Watch for reapplication even while another alert has priority or the HUD is hidden.
    if dismissed[1126] and (hasNamedAura(1126) or hasNamedAura(21849)) then dismissed[1126] = nil end
    if dismissed[467] and hasNamedAura(467) then dismissed[467] = nil end
    local nextID
    if not UnitIsDeadOrGhost("player") and not (db.hideMounted and IsMounted()) and not UnitOnTaxi("player") then
        local context = Watch.Context()
        if context ~= "capital" and context ~= "inn" then
            nextID = missingForm(context) or missingBuff()
        end
    end
    if current == nextID then return end
    current = nextID
    render()
    ping(current and db.sound and not unlocked and not preview)
end

hud:SetScript("OnMouseUp", function(_, button)
    local key = buffKeys[current]
    if button ~= "LeftButton" or unlocked or preview or not key then return end
    dismissed[key] = true
    update()
end)

function Watch.Apply()
    Watch.SetIconSize()
    update()
end

function Watch.RestoreOptions(keys)
    for _, key in ipairs(keys) do db[key] = defaults[key] end
end

local timer
function Watch.Test(id)
    if timer then timer:Cancel() end
    preview = id
    render()
    ping(db.sound)
    timer = C_Timer.NewTimer(4, function()
        preview, timer = nil, nil
        render()
    end)
end

local function report(label, id)
    DEFAULT_CHAT_FRAME:AddMessage("|cffff8000DW|r - " .. label .. ": " ..
        (id and ("Missing " .. (spellName(id) or tostring(id))) or "No pending reminder"))
end

function Watch.Check(kind)
    if kind == "test" then Watch.Test(1126) return true end
    if kind == "" or kind == "forms" then report("Forms", missingForm(Watch.Context())) end
    if kind == "" or kind == "buffs" then report("Buffs", missingBuff(true)) end
    return kind == "" or kind == "forms" or kind == "buffs"
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, event, arg)
    if event == "ADDON_LOADED" then
        if arg ~= name then return end
        self:UnregisterEvent(event)
        if type(DruidWatchDB) ~= "table" then DruidWatchDB = {} end
        db = DruidWatchDB
        Watch.db = db
        for key, value in pairs(defaults) do
            if type(db[key]) ~= type(value) then db[key] = value end
        end
        placeHUD()
        Watch.SetIconSize()
        Watch.CreateOptions()
        self:RegisterUnitEvent("UNIT_AURA", "player")
        for _, key in ipairs({"PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "UPDATE_SHAPESHIFT_FORM",
            "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_MOUNT_DISPLAY_CHANGED",
            "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_UPDATE_RESTING",
            "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_CONTROL_GAINED",
            "PLAYER_CONTROL_LOST"}) do
            self:RegisterEvent(key)
        end
        return
    end
    if event == "PLAYER_ENTERING_WORLD" or event == "SPELLS_CHANGED" then refreshSpells() end
    update()
end)
