--------------------------------------------------------------------------------
-- nugsConsumes
-- Copyright (c) 2026 nugs. All Rights Reserved.
-- Unauthorized copying, distribution, or modification is prohibited. See LICENSE.
--------------------------------------------------------------------------------
-- nugsConsumes  -  Core.lua
-- A row of buttons, one per consumable category (Data.lua). Each shows whether that
-- category's buff is up and for how long, and how many of the item are in the bags;
-- click it to use the best one you have. A key binding uses the next missing one.
--
-- Read from the Forever 1.60.1 (71346) API documentation:
--   * C_UnitAuras.GetPlayerAuraBySpellID / GetAuraDataBySpellName: plain ids and
--     names in, AuraData out. Both are SecretWhenUnitAuraRestricted, so this reads
--     buffs only OUT of combat - which is when buffing up happens - and the whole
--     row is hidden in combat by a state driver.
--   * C_Item.GetItemSpell(item) -> spellName, spellID: the buff an item applies,
--     for the items whose buff id is not in Data.lua.
--   * C_Item.GetWeaponEnchantInfo(slot) -> { hasEnchant, enchantType, timeLeft (ms) }
--     per enchant on that weapon. Forever has two slots per weapon: poisons come back
--     as enchantType Imbue, stones and oils as Temporary, and both can be on at once.
--
-- Using an item is a protected action, so every button is a SecureActionButton and
-- its attributes are only ever changed out of combat. Clicks act on release for the
-- mouse and follow ActionButtonUseKeyDown for keys (SecureActionButton_OnClick).
--
-- Retail (12.x, read from the live API documentation): the same aura calls, but in
-- a restricted context (a keystone run, a boss encounter) they return secrets even
-- out of combat. C_Secrets.ShouldAurasBeSecret() says so up front; then only the
-- class buffs are judged (Blizzard declassified those) and the rest stand down
-- rather than claim something is missing that cannot be seen.
--------------------------------------------------------------------------------

local ADDON_NAME, NC = ...

NC.name    = ADDON_NAME
NC.version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version"))
             or "0.1.0"

local PREFIX = "|cff6fc2ffnugsConsumes|r: "
function NC.Print(msg)
    print(PREFIX .. tostring(msg))
end

NC.ICON = "Interface\\AddOns\\nugsConsumes\\icon"

local BUTTON_SIZE = 36
local WARN_SECONDS = 5 * 60   -- a buff with less than this left is flagged again

local issecretvalue = _G.issecretvalue
local function Plain(v)
    if v == nil then return nil end
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end
NC.Plain = Plain

--------------------------------------------------------------------------------
-- Saved variables (account-wide)
--   itemIDs = { [name] = id }   learned from the bags, for items Data.lua has no id for
--   point, x, y                 where the row sits
--   show    = { always, party, raid, pvp }   where the row shows; any mix (Options.lua)
--   locked  = true hides the title too - nothing left to grab or click but buttons
--   edits   = { [list key] = ... }   the player's changes to the lists (Edits.lua)
--   off     = { [list key] = { [cat key] = true } }   categories switched off (Edits.lua)
--   pick    = { ["Name-Realm"] = { [talent group] = list key } }   a list chosen by
--             hand instead of by talents (Spec.lua)
--   hideWhen = { flying, vehicle, petBattle }   hide the row then (nugsHide.lua).
--             On Forever only a flight path ever counts - there is no flying,
--             vehicle or pet battle to be in - but the switches are the family's.
--------------------------------------------------------------------------------

-- Every switch is spelled out, off as well as on: a nugsSuite profile string carries
-- only what differs from these, and a switch that is merely absent cannot differ.
NC.defaults = {
    show     = { always = true, party = false, raid = false, pvp = false },
    hideWhen = NC.HIDE_DEFAULTS,
    locked   = false,
    edits    = {},
    off      = {},
}

local function InitDB()
    nugsConsumesDB = nugsConsumesDB or {}
    local db = nugsConsumesDB
    if type(db.itemIDs) ~= "table" then db.itemIDs = {} end
    if type(db.edits) ~= "table" then db.edits = {} end
    if type(db.off) ~= "table" then db.off = {} end
    if type(db.show) ~= "table" then
        -- 0.1/0.2 kept one word; carry it over rather than reset the choice.
        if db.mode == "instance" then
            db.show = { party = true, raid = true }
        elseif db.mode == "hidden" then
            db.show = {}
        else
            db.show = { always = true }
        end
    end
    db.mode = nil
    -- Older versions left a switched-off place out instead of saying false.
    for k in pairs(NC.defaults.show) do db.show[k] = db.show[k] == true end
    -- Changes can arrive in a profile string from another player: an entry without its
    -- four parts would be an error at every login, so it is dropped.
    for key, e in pairs(db.edits) do
        if type(e) ~= "table" or type(e.add) ~= "table" or type(e.remove) ~= "table"
            or type(e.cats) ~= "table" or type(e.hide) ~= "table" then
            db.edits[key] = nil
        end
    end
    for key, off in pairs(db.off) do
        if type(off) ~= "table" then db.off[key] = nil end
    end
    -- Each switch filled on its own, so one added later reaches existing players.
    if type(db.hideWhen) ~= "table" then db.hideWhen = {} end
    for k, v in pairs(NC.HIDE_DEFAULTS) do
        if db.hideWhen[k] == nil then db.hideWhen[k] = v end
    end
    NC.db = db
    NC.MigrateEdits()
end

--------------------------------------------------------------------------------
-- Which categories apply to this character
--------------------------------------------------------------------------------

local active = {}   -- this list's categories, in order

-- The list is chosen by spec on Forever and by class on retail (Spec.lua's
-- NC.ListKey), with the player's own changes on top (Edits.lua). No list at all means
-- an empty row, which stays hidden until the player makes one in the editor.
local wanted
local function BuildActive()
    wipe(active)
    wanted = nil
    local _, class = UnitClass("player")
    NC.class = class
    NC.listKey = NC.ListKey()
    local profile = NC.listKey and NC.MergedProfile(NC.listKey)
    NC.profile = profile
    -- A category switched off in the editor keeps its items but gets no button.
    for _, cat in ipairs(profile or {}) do
        if NC.IsTracked(NC.listKey, cat.key) then active[#active + 1] = cat end
    end
end
NC.active = active

--------------------------------------------------------------------------------
-- Items: ids, bag counts, icons
--------------------------------------------------------------------------------

local function ItemID(entry)
    return entry.item or (NC.db and NC.db.itemIDs[entry.name])
end

-- Names we look for, for the bag scan: every list's, and the player's additions.
local function WantedNames()
    if wanted then return wanted end
    wanted = {}
    for _, cat in ipairs(NC.CATEGORIES) do
        for _, entry in ipairs(cat.items) do wanted[entry.name] = entry end
    end
    for _, cat in ipairs(active) do
        for _, entry in ipairs(cat.items) do wanted[entry.name] = wanted[entry.name] or entry end
    end
    return wanted
end

local function ItemName(itemID, link)
    local name = C_Item and C_Item.GetItemNameByID and Plain(C_Item.GetItemNameByID(itemID))
    if not name and type(link) == "string" then name = link:match("%[(.-)%]") end
    return name
end

-- Learn the id of every listed item that is in the bags by name.
function NC.ScanBags()
    if not (C_Container and C_Container.GetContainerNumSlots) then return end
    local names = WantedNames()
    local lastBag = _G.NUM_TOTAL_EQUIPPED_BAG_SLOTS or _G.NUM_BAG_SLOTS or 4
    for bag = 0, lastBag do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local id = info and Plain(info.itemID)
            if id then
                local name = ItemName(id, Plain(info.hyperlink))
                local entry = name and names[name]
                if entry and not entry.item and NC.db.itemIDs[name] ~= id then
                    NC.db.itemIDs[name] = id
                end
            end
        end
    end
end

function NC.Count(entry)
    local id = ItemID(entry)
    if not id then return 0 end
    local ok, n = pcall(C_Item.GetItemCount, id)
    return ok and Plain(n) or 0
end

local function IsFood(entry)
    local id = ItemID(entry)
    if not id then return false end
    local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(id)
    return classID == 0 and subclassID == 5   -- Consumable: Food & Drink
end

local function Icon(entry)
    local id = ItemID(entry)
    local icon = id and C_Item.GetItemIconByID and Plain(C_Item.GetItemIconByID(id))
    if not icon and entry and entry.aura then icon = Plain(C_Spell.GetSpellTexture(entry.aura)) end
    return icon or 134400   -- question mark until the item is known
end
NC.Icon = Icon

--------------------------------------------------------------------------------
-- The weapon in a hand. Read from the equipped item's class and subclass
-- (C_Item.GetItemInfoInstant, plain): nil when the slot is empty or holds no weapon
-- (a shield or an off-hand frill), else "edged", "blunt" or "other".
--------------------------------------------------------------------------------

local function WeaponKinds()
    local W = Enum and Enum.ItemWeaponSubclass
    if not W then return {}, {}, {} end
    local edged = { [W.Axe1H] = true, [W.Axe2H] = true, [W.Polearm] = true, [W.Sword1H] = true,
                    [W.Sword2H] = true, [W.Dagger] = true, [W.Warglaive] = true }
    local blunt = { [W.Mace1H] = true, [W.Mace2H] = true, [W.Staff] = true }
    local ranged = {}
    for _, k in ipairs({ "Bows", "Guns", "Crossbow" }) do
        if W[k] then ranged[W[k]] = true end
    end
    return edged, blunt, ranged
end

local function WeaponSubclass(slot)
    local id = Plain(GetInventoryItemID("player", slot))
    if not id then return nil end
    local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(id)
    local weaponClass = Enum and Enum.ItemClass and Enum.ItemClass.Weapon or 2
    if Plain(classID) ~= weaponClass then return nil end
    return Plain(subClassID)
end

function NC.StaffIn(slot)
    local W = Enum and Enum.ItemWeaponSubclass
    return W ~= nil and WeaponSubclass(slot) == W.Staff
end

function NC.WeaponIn(slot)
    local subClassID = WeaponSubclass(slot)
    if not subClassID then return nil end
    local edged, blunt, ranged = WeaponKinds()
    if edged[subClassID] then return "edged" end
    if blunt[subClassID] then return "blunt" end
    if ranged[subClassID] then return "ranged" end
    return "other"
end

-- Does this item go on the weapon in this category's hand?
local function Fits(cat, entry)
    if not (cat.weapon and entry.fits) then return true end
    local kind = NC.WeaponIn(cat.slot)
    return kind == nil or kind == "other" or kind == entry.fits
end

-- The best item of a category that is in the bags and fits, or nil.
function NC.BestInBags(cat)
    for _, entry in ipairs(cat.items) do
        if Fits(cat, entry) and NC.Count(entry) > 0 then return entry end
    end
end

--------------------------------------------------------------------------------
-- Is a category's buff up?  Returns secondsLeft (math.huge when it has no
-- expiry) and what is up, or nil when it is missing.
--------------------------------------------------------------------------------

local function AuraLeft(aura)
    if type(aura) ~= "table" then return nil end
    local expires = Plain(aura.expirationTime)
    if not expires or expires == 0 then return math.huge end
    return math.max(0, expires - GetTime())
end

local function BySpellID(id)
    if not id then return nil end
    local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
    return ok and AuraLeft(aura) or nil
end

local function BySpellName(name)
    if not (name and C_UnitAuras.GetAuraDataBySpellName) then return nil end
    local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", name, "HELPFUL")
    return ok and AuraLeft(aura) or nil
end

local function ItemSpell(entry)
    local id = ItemID(entry)
    if not (id and C_Item.GetItemSpell) then return nil end
    local ok, spellName, spellID = pcall(C_Item.GetItemSpell, id)
    if not ok then return nil end
    return Plain(spellName), Plain(spellID)
end

-- kind: "imbue" (poisons), "temp" (stones, oils) or nil for either.
local function WeaponLeft(weaponSlot, kind)
    if C_Item.GetWeaponEnchantInfo then
        local ok, enchants = pcall(C_Item.GetWeaponEnchantInfo, weaponSlot)
        if ok and type(enchants) == "table" then
            local T = Enum and Enum.ItemEnchantType or {}
            local permanent, temporary, imbue = T.Permanent or 1, T.Temporary or 2, T.Imbue or 3
            local want = (kind == "imbue" and imbue) or (kind == "temp" and temporary) or nil
            for _, e in ipairs(enchants) do
                local t = Plain(e.enchantType)
                if Plain(e.hasEnchant) and t ~= permanent and (want == nil or t == want) then
                    local ms = Plain(e.timeLeft)
                    return ms and ms / 1000 or math.huge
                end
            end
            return nil
        end
    end
    -- The legacy form: hasMain, mainMs, _, _, hasOff, offMs.
    if _G.GetWeaponEnchantInfo then
        local hasMain, mainMs, _, _, hasOff, offMs = _G.GetWeaponEnchantInfo()
        if weaponSlot == 0 and Plain(hasMain) then return (Plain(mainMs) or 0) / 1000 end
        if weaponSlot == 1 and Plain(hasOff) then return (Plain(offMs) or 0) / 1000 end
    end
    return nil
end

-- A Well Fed buff by its icon: the buff's name and id differ per food, the icon
-- does not. Out of combat and unrestricted only (the caller's guard).
local function ByIcon(icons)
    if not (icons and C_UnitAuras.GetAuraDataByIndex) then return nil end
    local want = {}
    for _, icon in ipairs(icons) do want[icon] = true end
    for i = 1, 80 do
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not ok or type(aura) ~= "table" then return nil end
        local icon = Plain(aura.icon)
        if icon and want[icon] then return AuraLeft(aura) end
    end
    return nil
end

-- Can buffs be read here? Retail withholds them in a restricted context (a keystone
-- run, an encounter) even out of combat; Forever never does.
function NC.AurasRestricted()
    local S = _G.C_Secrets
    if not (S and S.ShouldAurasBeSecret) then return false end
    local ok, v = pcall(S.ShouldAurasBeSecret)
    if not ok then return false end
    if issecretvalue and issecretvalue(v) then return true end
    return v == true
end

local function Known(spellID)
    local SB = _G.C_SpellBook
    if SB and SB.IsSpellKnownOrInSpellBook then
        local ok, known = pcall(SB.IsSpellKnownOrInSpellBook, spellID, nil, true)
        if ok and Plain(known) ~= nil then return Plain(known) == true end
    end
    if IsPlayerSpell then return IsPlayerSpell(spellID) == true end
    return false
end
NC.Known = Known

-- Does this category not apply to this character at all?
function NC.Skipped(cat)
    if cat.staffOnly and not NC.StaffIn(cat.slot) then return true end
    if cat.skipRace and select(2, UnitRace("player")) == cat.skipRace then return true end
    -- A self-cast buff of another class, or one with no spell of it known yet.
    if cat.spellBuff then
        if NC.class ~= cat.spellBuff.class then return true end
        local any = false
        for _, id in ipairs(cat.spellBuff.spells) do
            if Known(id) then any = true; break end
        end
        if not any then return true end
    end
    for _, id in ipairs(cat.skipIfKnown or {}) do
        if Known(id) then return true end
    end
    return false
end

--------------------------------------------------------------------------------
-- Class buffs (retail). Read for every group member with GetUnitAuraBySpellID,
-- which answers for these buffs even where other auras are withheld.
--------------------------------------------------------------------------------

local function GroupUnits()
    local out = {}
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do out[#out + 1] = "raid" .. i end
    else
        out[1] = "player"
        for i = 1, GetNumSubgroupMembers() do out[#out + 1] = "party" .. i end
    end
    return out
end

local function UnitHasBuff(unit, auras)
    for _, id in ipairs(auras) do
        local ok, aura
        if UnitIsUnit(unit, "player") then
            ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
        else
            ok, aura = pcall(C_UnitAuras.GetUnitAuraBySpellID, unit, id)
        end
        if ok and type(aura) == "table" then return true, AuraLeft(aura) end
    end
    return false
end

-- {
--   present  someone else in the group can cast it
--   mine     you can cast it
--   left     seconds left on you, or nil when you lack it
--   missing  (when mine) how many in the group lack it, you included
-- }
function NC.RaidBuffStatus(cat)
    local rb = cat.raidBuff
    local out = { present = false, mine = false, missing = 0 }
    out.mine = NC.class == rb.class and Known(rb.cast)
    for _, unit in ipairs(GroupUnits()) do
        if UnitExists(unit) then
            local _, class = UnitClass(unit)
            if class == rb.class and not UnitIsUnit(unit, "player") and UnitIsConnected(unit) then
                out.present = true
            end
            -- Visible: near enough for the client to know its buffs at all.
            if out.mine and UnitIsConnected(unit) and UnitIsVisible(unit) and not UnitIsDeadOrGhost(unit) then
                if not UnitHasBuff(unit, rb.auras) then out.missing = out.missing + 1 end
            end
        end
    end
    local has, left = UnitHasBuff("player", rb.auras)
    out.left = has and left or nil
    return out
end

--------------------------------------------------------------------------------
-- Self-cast buffs (retail rogue poisons): spells whose buff is on you.
-- {
--   left   seconds left, nil when not enough are up
--   up     { [spellID] = seconds left } for each one up
--   need   how many must be up (two with Dragon-Tempered Blades)
--   cast   the spell a click casts, or nil when none is known
-- }
--------------------------------------------------------------------------------

function NC.SpellBuffStatus(cat)
    local sb = cat.spellBuff
    local out = { up = {}, need = (sb.needTwoIfKnown and Known(sb.needTwoIfKnown)) and 2 or 1 }
    local count, lowest, lowestID, known = 0, nil, nil, 0
    for _, id in ipairs(sb.spells) do
        if Known(id) then known = known + 1 end
        local left = BySpellID(id)
        if left then
            out.up[id] = left
            count = count + 1
            if not lowest or left < lowest then lowest, lowestID = left, id end
        end
    end
    -- Never more than you can cast: two wanted but only one known means one.
    out.need = math.max(1, math.min(out.need, known))
    if count >= out.need then out.left = lowest end
    -- Too few up: the best known one that is not. Enough up but running out: the one
    -- that runs out first, so the player's own choice is refreshed, not replaced.
    if count < out.need then
        for _, id in ipairs(sb.spells) do
            if not out.up[id] and Known(id) then out.cast = id; break end
        end
    end
    out.cast = out.cast or lowestID
    return out
end

function NC.Status(cat)
    if cat.spellBuff then return NC.SpellBuffStatus(cat).left end
    if cat.weapon then
        local left = WeaponLeft(cat.weapon, cat.enchant)
        if left then return left end
        -- An imbue that shows as a buff instead (the mage scrolls carry its id).
        for _, entry in ipairs(cat.items) do
            left = BySpellID(entry.aura)
            if left then return left, entry end
        end
        return nil
    end
    for _, id in ipairs(cat.auras or {}) do
        local left = BySpellID(id)
        if left then return left end
    end
    for _, entry in ipairs(cat.items) do
        local left = BySpellID(entry.aura)
        if left then return left, entry end
        -- An item's own spell is its buff for elixirs, flasks and jujus. Food's own
        -- spell is the eating ("Food"), never the buff, so it is not asked.
        if not cat.food then
            local spellName, spellID = ItemSpell(entry)
            left = BySpellID(spellID) or BySpellName(spellName)
            -- Food put in a category of your own is still food.
            if not left and IsFood(entry) then left = BySpellName("Well Fed") end
            if left then return left, entry end
        end
    end
    for _, name in ipairs(cat.buffNames or {}) do
        local left = BySpellName(name)
        if left then return left end
    end
    return ByIcon(cat.buffIcons)
end

--------------------------------------------------------------------------------
-- Secure attributes: what a click uses. Out of combat only.
--------------------------------------------------------------------------------

local function SetUse(button, cat, entry)
    -- A class buff of your own: the click casts it.
    if cat and cat.raidBuff and entry == "cast" then
        button:SetAttribute("type", "spell")
        button:SetAttribute("spell", cat.raidBuff.cast)
        button:SetAttribute("item", nil)
        button:SetAttribute("macrotext", nil)
        return
    end
    -- A self-cast buff: entry is the spell id to cast.
    if cat and cat.spellBuff then
        button:SetAttribute("type", type(entry) == "number" and "spell" or nil)
        button:SetAttribute("spell", type(entry) == "number" and entry or nil)
        button:SetAttribute("item", nil)
        button:SetAttribute("macrotext", nil)
        return
    end
    button:SetAttribute("spell", nil)
    local id = type(entry) == "table" and ItemID(entry)
    if not id then
        button:SetAttribute("type", nil)
        button:SetAttribute("item", nil)
        button:SetAttribute("macrotext", nil)
        return
    end
    if cat.weapon then
        button:SetAttribute("type", "macro")
        button:SetAttribute("macrotext", ("/use item:%d\n/use %d"):format(id, cat.slot))
        button:SetAttribute("item", nil)
    else
        button:SetAttribute("type", "item")
        button:SetAttribute("item", "item:" .. id)
        button:SetAttribute("macrotext", nil)
    end
end

--------------------------------------------------------------------------------
-- The row
--------------------------------------------------------------------------------

local row, header, nextButton
local buttons = {}
NC.buttons = buttons

-- Rounded up, as Blizzard's own buff timers are: a fresh 30-minute elixir reads
-- "30m", not "29m".
local function FormatLeft(left)
    if left == math.huge then return "" end
    if left > 3600 then return ("%dh"):format(math.ceil(left / 3600)) end
    if left > 60 then return ("%dm"):format(math.ceil(left / 60)) end
    return ("%ds"):format(math.ceil(left))
end

local function ShowTooltip(self)
    local cat = self.cat
    if not cat then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(cat.label)
    if cat.raidBuff then
        local rb = self.rb or {}
        local className = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[cat.raidBuff.class])
                          or cat.raidBuff.class
        if rb.left == math.huge then
            GameTooltip:AddLine("You have it", 0.3, 1, 0.3)
        elseif rb.left then
            GameTooltip:AddLine(("You have it - %s left"):format(FormatLeft(rb.left)), 1, 0.82, 0)
        else
            GameTooltip:AddLine("You do not have it", 1, 0.3, 0.3)
        end
        if rb.mine then
            GameTooltip:AddLine(("%d in your group without it."):format(rb.missing or 0), 1, 1, 1)
            GameTooltip:AddLine("Click: cast " .. cat.label, 0.6, 0.8, 1)
        else
            GameTooltip:AddLine(("Ask your %s."):format(className), 0.6, 0.8, 1)
        end
        GameTooltip:Show()
        return
    end
    if cat.spellBuff then
        local sb = self.sb or NC.SpellBuffStatus(cat)
        local left = sb.left
        if left and left >= WARN_SECONDS then
            GameTooltip:AddLine(("Up - %s left"):format(left == math.huge and "no expiry" or FormatLeft(left)), 0.3, 1, 0.3)
        elseif left then
            GameTooltip:AddLine(("Running out - %s left"):format(FormatLeft(left)), 1, 0.82, 0)
        else
            GameTooltip:AddLine(sb.need > 1 and "Missing - two can be up" or "Missing", 1, 0.3, 0.3)
        end
        for _, id in ipairs(cat.spellBuff.spells) do
            if Known(id) then
                local name = C_Spell and C_Spell.GetSpellName and Plain(C_Spell.GetSpellName(id)) or tostring(id)
                local up = sb.up[id]
                if up then
                    GameTooltip:AddDoubleLine(name, up == math.huge and "up" or FormatLeft(up), 1, 1, 1, 0.3, 1, 0.3)
                else
                    GameTooltip:AddDoubleLine(name, "-", 0.6, 0.6, 0.6, 0.6, 0.6, 0.6)
                end
            end
        end
        if sb.cast then
            local name = C_Spell and C_Spell.GetSpellName and Plain(C_Spell.GetSpellName(sb.cast)) or tostring(sb.cast)
            GameTooltip:AddLine("Click: cast " .. name, 0.6, 0.8, 1)
        end
        GameTooltip:Show()
        return
    end
    local left = self.left
    if left and left >= WARN_SECONDS then
        GameTooltip:AddLine(("Up - %s left"):format(left == math.huge and "no expiry" or FormatLeft(left)), 0.3, 1, 0.3)
    elseif left then
        GameTooltip:AddLine(("Running out - %s left"):format(FormatLeft(left)), 1, 0.82, 0)
    else
        GameTooltip:AddLine("Missing", 1, 0.3, 0.3)
    end
    -- A short list shows every item, carried or not; a long one (retail food has
    -- dozens) only what is in the bags.
    local long, shown = #cat.items > 8, 0
    for _, entry in ipairs(cat.items) do
        local n = NC.Count(entry)
        if (n > 0 or not long) and shown < 10 then
            local r, g, b = 0.6, 0.6, 0.6
            if n > 0 then r, g, b = 1, 1, 1 end
            GameTooltip:AddDoubleLine(entry.name, ("%d in bags"):format(n), r, g, b, r, g, b)
            shown = shown + 1
        end
    end
    local use = NC.BestInBags(cat)
    if use then
        GameTooltip:AddLine("Click: use " .. use.name, 0.6, 0.8, 1)
    else
        GameTooltip:AddLine("None in your bags", 1, 0.3, 0.3)
    end
    GameTooltip:Show()
end

local function MakeButton(i)
    local b = CreateFrame("Button", "nugsConsumesButton" .. i, row, "SecureActionButtonTemplate")
    b:SetSize(BUTTON_SIZE, BUTTON_SIZE)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b.border = b:CreateTexture(nil, "BACKGROUND")
    b.border:SetPoint("TOPLEFT", -2, 2)
    b.border:SetPoint("BOTTOMRIGHT", 2, -2)
    b.border:SetColorTexture(0, 0, 0, 1)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    b.count:SetPoint("BOTTOMRIGHT", -2, 2)
    b.time = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.time:SetPoint("TOP", b, "BOTTOM", 0, -2)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetScript("OnEnter", ShowTooltip)
    b:SetScript("OnLeave", GameTooltip_Hide)
    return b
end

-- The row's skin is the family's: a slim title bar with the storm-blue
-- underline while unlocked, and nothing behind the buttons - they float over the
-- world. The buttons keep their full red / amber borders, so a missing flask still
-- reads at a glance mid-raid.
local MIN_WIDTH = 190   -- the title and its status both fit, and stay grabbable
local HANDLE_H  = 20    -- the title bar
local PAD       = 4     -- row edge to button (the 2px state border sits inside it)
local BTN_TOP   = HANDLE_H + 6
local ROW_H     = BTN_TOP + BUTTON_SIZE + 20   -- room under the buttons for the time

-- Icons are cropped to their middle 80%: the art's own silver frame sits in the outer
-- ring, and would double up with the state border. Set after every SetTexture rather
-- than trusting it to keep the crop.
local ZOOM = 0.10
local function SetIcon(b, texture)
    b.icon:SetTexture(texture)
    b.icon:SetTexCoord(ZOOM, 1 - ZOOM, ZOOM, 1 - ZOOM)
end

local function Layout()
    for i, cat in ipairs(active) do
        local b = buttons[i] or MakeButton(i)
        buttons[i] = b
        b.cat = cat
    end
    for i = #active + 1, #buttons do buttons[i]:Hide() end
end

-- Only the categories still needed are shown, packed left to right with no gaps.
-- Buttons are protected: this runs out of combat only (NC.Update's guard).
local function Pack()
    local n = 0
    for i = 1, #active do
        local b = buttons[i]
        if b.needed then
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", row, "TOPLEFT", PAD + n * (BUTTON_SIZE + 6), -BTN_TOP)
            b:Show()
            n = n + 1
        else
            b:Hide()
        end
    end
    row:SetSize(math.max(MIN_WIDTH, PAD * 2 + n * (BUTTON_SIZE + 6) - 6), n > 0 and ROW_H or HANDLE_H)
    return n
end

-- Repaint everything. Reads buffs, so only out of combat (the row is hidden in it).
function NC.Update()
    if not row or InCombatLockdown() then return end
    local done, firstMissing = 0, nil
    local restricted = NC.AurasRestricted()
    NC.restricted = restricted
    for i, cat in ipairs(active) do
        local b = buttons[i]
        b.rb, b.sb = nil, nil
        -- A hand with no weapon in it (a shield, nothing) has nothing to enchant;
        -- a category this character never needs; or, where buffs cannot be read,
        -- anything but a class buff: no button, rather than a wrong "missing".
        if (cat.weapon and not NC.WeaponIn(cat.slot)) or NC.Skipped(cat)
            or (restricted and not cat.raidBuff) then
            b.needed, b.left = false, nil
            SetUse(b, cat, nil)
        elseif cat.raidBuff then
            local rb = NC.RaidBuffStatus(cat)
            b.rb, b.left = rb, rb.left
            -- Yours to cast: needed while anyone lacks it. Someone else's: while you do.
            if rb.mine then
                b.needed = rb.missing > 0 or not (rb.left and rb.left >= WARN_SECONDS)
            else
                b.needed = rb.present and not (rb.left and rb.left >= WARN_SECONDS)
            end
            local icon = C_Spell and C_Spell.GetSpellTexture and Plain(C_Spell.GetSpellTexture(cat.raidBuff.cast))
            SetIcon(b, icon or 134400)
            b.icon:SetDesaturated(not rb.mine)
            b.count:SetText(rb.mine and rb.missing > 0 and tostring(rb.missing) or "")
            if b.needed then
                if rb.left then
                    b.border:SetColorTexture(1, 0.75, 0, 1)
                    b.time:SetText(FormatLeft(rb.left))
                    b.time:SetTextColor(1, 0.82, 0)
                else
                    b.border:SetColorTexture(0.9, 0.1, 0.1, 1)
                    b.time:SetText("")
                end
                if rb.mine and not firstMissing then firstMissing = { cat = cat, entry = "cast" } end
            else
                done = done + 1
            end
            SetUse(b, cat, rb.mine and "cast" or nil)
        elseif cat.spellBuff then
            local sb = NC.SpellBuffStatus(cat)
            b.sb, b.left = sb, sb.left
            local icon = sb.cast and C_Spell and C_Spell.GetSpellTexture and Plain(C_Spell.GetSpellTexture(sb.cast))
            SetIcon(b, icon or 134400)
            b.icon:SetDesaturated(sb.cast == nil)
            b.count:SetText("")
            b.needed = not (sb.left and sb.left >= WARN_SECONDS)
            if not b.needed then
                done = done + 1
            else
                if sb.left then
                    b.border:SetColorTexture(1, 0.75, 0, 1)   -- running out
                    b.time:SetText(FormatLeft(sb.left))
                    b.time:SetTextColor(1, 0.82, 0)
                else
                    b.border:SetColorTexture(0.9, 0.1, 0.1, 1) -- missing
                    b.time:SetText("")
                end
                b.icon:SetAlpha(1)
                if sb.cast and not firstMissing then firstMissing = { cat = cat, entry = sb.cast } end
            end
            SetUse(b, cat, sb.cast)
        else
            local left = NC.Status(cat)
            b.left = left
            local use = NC.BestInBags(cat)
            local shown = use or cat.items[1]
            SetIcon(b, Icon(shown))
            b.count:SetText(use and tostring(NC.Count(use)) or "0")
            b.icon:SetDesaturated(use == nil)

            -- Up: the button goes away entirely - nothing to click, nothing to see.
            -- Running out (under WARN_SECONDS) brings it back so it can be refreshed.
            b.needed = not (left and left >= WARN_SECONDS)
            if not b.needed then
                done = done + 1
            else
                if left then
                    b.border:SetColorTexture(1, 0.75, 0, 1)   -- running out
                    b.time:SetText(FormatLeft(left))
                    b.time:SetTextColor(1, 0.82, 0)
                else
                    b.border:SetColorTexture(0.9, 0.1, 0.1, 1) -- missing
                    b.time:SetText("")
                end
                b.icon:SetAlpha(1)
                if use and not firstMissing then firstMissing = { cat = cat, entry = use } end
            end
            SetUse(b, cat, use)
        end
    end
    local needed = Pack()
    -- The status at the right of the title bar: blue while something is needed, green
    -- when nothing is. Restricted, only class buffs were judged, so it says so rather
    -- than "all up" (the title's tooltip explains why).
    if restricted then
        header:SetText(needed == 0 and "|cff59e673class buffs up|r"
                       or ("|cff8cd2ffclass buffs: %d|r"):format(needed))
    elseif needed == 0 then
        header:SetText("|cff59e673all up|r")
    else
        header:SetText(("|cff8cd2ff%d needed|r"):format(needed))
    end
    if firstMissing then
        SetUse(nextButton, firstMissing.cat, firstMissing.entry)
    else
        SetUse(nextButton, nil, nil)
    end
    NC.done, NC.total = done, #active
end

-- For nugsRaidReady, which says so when you walk into a dungeon or raid: what the row
-- shows as needed right now, { label, left, none } each. `left` is the seconds on a buff
-- running out, `none` that there is nothing in the bags for it. nil when there is no
-- saying: in combat, or anywhere the row is set not to show.
function NC.Needed()
    if not row or InCombatLockdown() or not NC.WantShown() then return nil end
    NC.Update()
    local out = {}
    for i, cat in ipairs(active) do
        local b = buttons[i]
        if b.needed then
            out[#out + 1] = {
                label = cat.label, left = b.left,
                none = not (cat.raidBuff or cat.spellBuff) and NC.BestInBags(cat) == nil,
            }
        end
    end
    return out
end

-- "Where is it?": pulses a light around the buttons for a few seconds. A frame of its own
-- over the row, as the row is secure and this is not.
local light
function NC.PointOut()
    local first, last
    for i = 1, #active do
        if buttons[i].needed then
            first = first or buttons[i]
            last = buttons[i]
        end
    end
    if not (first and row:IsVisible()) then return false end
    if not light then
        light = CreateFrame("Frame", "nugsConsumesLight", UIParent)
        light:SetFrameStrata("HIGH")
        local r, g, b = unpack(NC.C.accent)
        local fill = light:CreateTexture(nil, "BACKGROUND")
        fill:SetAllPoints()
        fill:SetColorTexture(r, g, b, 0.22)
        for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
                                { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
            local edge = light:CreateTexture(nil, "BORDER")
            edge:SetPoint(side[1]); edge:SetPoint(side[2])
            edge:SetSize(3, 3)
            edge:SetColorTexture(r, g, b, 1)
        end
        light:SetScript("OnUpdate", function(self, dt)
            self.t = self.t + dt
            if self.t >= 4 or not row:IsVisible() then self:Hide() return end
            self:SetAlpha(math.abs(math.cos(self.t * math.pi)))
        end)
    end
    light.t = 0
    light:SetAlpha(1)
    light:ClearAllPoints()
    light:SetPoint("TOPLEFT", first, "TOPLEFT", -10, 10)
    light:SetPoint("BOTTOMRIGHT", last, "BOTTOMRIGHT", 10, -10)
    light:Show()
    return true
end

-- Does the "show when" choice cover where the player is now?
-- IsInInstance's type: "party", "raid", "pvp" (battleground), "arena", "none", ...
function NC.WantShown()
    local show = NC.db.show
    if show.always then return true end
    local _, kind = IsInInstance()
    if kind == "party" then return show.party == true end
    if kind == "raid" then return show.raid == true end
    if kind == "pvp" or kind == "arena" then return show.pvp == true end
    return false
end

-- Shown out of combat when chosen; a state driver hides it in combat, because a
-- protected frame cannot be shown or hidden by Lua there. A change made in combat
-- (from the options window) lands on PLAYER_REGEN_ENABLED.
--
-- "Hide while flying" is one more reason here, not a Show/Hide of its own: the row
-- is secure, so it changes only out of combat like the rest. A flight path cannot
-- start in combat, and a vehicle fight already has the row hidden by the driver;
-- whatever changed meanwhile is read again on PLAYER_REGEN_ENABLED.
function NC.ApplyVisibility()
    if not row or InCombatLockdown() then return end
    local want = #active > 0 and NC.WantShown() and not NC.HideReason(NC.db.hideWhen)
    UnregisterStateDriver(row, "visibility")
    if want then
        RegisterStateDriver(row, "visibility", "[combat] hide; show")
    else
        row:Hide()
    end
end

local function SavePos()
    -- By its top left corner, whatever corner the drag left it on: the row grows and
    -- shrinks with what is missing, and any other corner makes the title jump about.
    local left, top = row:GetLeft(), row:GetTop()
    if not (left and top) then return end
    local screenTop = UIParent:GetTop() * UIParent:GetEffectiveScale() / row:GetEffectiveScale()
    NC.db.point, NC.db.x, NC.db.y = "TOPLEFT", left, top - screenTop
    NC.PlaceRow()
end

function NC.PlaceRow()
    row:ClearAllPoints()
    if NC.db.point then
        row:SetPoint(NC.db.point, UIParent, NC.db.point, NC.db.x or 0, NC.db.y or 0)
    else
        row:SetPoint("TOP", UIParent, "TOP", 0, -120)
    end
end

local function Build()
    if row then return end
    row = CreateFrame("Frame", "nugsConsumesFrame", UIParent, "SecureHandlerStateTemplate")
    NC.row = row
    row:SetClampedToScreen(true)
    row:SetFrameStrata("MEDIUM")

    local C = NC.C   -- the family colours, from Options.lua

    -- The title bar: the family header in miniature. Drags the row, right-click locks.
    local handle = CreateFrame("Frame", nil, row)
    handle:SetPoint("TOPLEFT", row, "TOPLEFT", 1, -1)
    handle:SetPoint("TOPRIGHT", row, "TOPRIGHT", -1, -1)
    handle:SetHeight(HANDLE_H - 1)
    local hbg = handle:CreateTexture(nil, "BACKGROUND")
    hbg:SetAllPoints()
    hbg:SetColorTexture(0.10, 0.10, 0.10, 1)
    local accent = handle:CreateTexture(nil, "OVERLAY")
    accent:SetPoint("BOTTOMLEFT"); accent:SetPoint("BOTTOMRIGHT")
    accent:SetHeight(2)
    accent:SetColorTexture(unpack(C.accent))
    local icon = handle:CreateTexture(nil, "OVERLAY")
    icon:SetSize(13, 13)
    icon:SetPoint("LEFT", 5, 1)
    icon:SetTexture(NC.ICON)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local title = handle:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("LEFT", icon, "RIGHT", 5, 0)
    title:SetText("nugsConsumes")
    title:SetTextColor(unpack(C.gold))
    header = handle:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    header:SetPoint("RIGHT", handle, "RIGHT", -6, 1)
    header:SetJustifyH("RIGHT")
    NC.header = header
    handle:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("nugsConsumes")
        if NC.restricted then
            GameTooltip:AddLine("The game hides most buffs from addons here, so only class buffs are checked.",
                1, 0.82, 0, true)
        end
        if NC.db.locked then
            GameTooltip:AddLine("Locked. Right-click to unlock.", 1, 1, 1)
        else
            GameTooltip:AddLine("Drag to move. Right-click to lock.", 1, 1, 1)
        end
        GameTooltip:AddLine("/ncons for options and locking.", 0.6, 0.8, 1)
        GameTooltip:Show()
    end)
    handle:SetScript("OnLeave", GameTooltip_Hide)
    -- HookScript, not SetScript: nugsMove owns this handle's drag scripts.
    handle:HookScript("OnMouseUp", function(self, mouse)
        if mouse == "RightButton" then NC.SetLocked(not NC.db.locked) end
    end)
    NC.handle = handle

    -- The key binding's target: always set to the first missing category's item.
    nextButton = CreateFrame("Button", "nugsConsumesNext", UIParent, "SecureActionButtonTemplate")
    nextButton:RegisterForClicks("AnyUp", "AnyDown")
    nextButton:Hide()

    BuildActive()
    Layout()
    if NC.InstallMove then
        NC.InstallMove(row, {
            label = "the consumables row", handle = handle, onEnd = SavePos,
            mouse = false,   -- only the handle takes the mouse; the gaps click through
            canMove = function() return not NC.db.locked end,
        })
    end
    NC.PlaceRow()
    NC.ApplyLock()
    NC.ApplyVisibility()
    NC.Update()
end

-- After an edit: rebuild the list and its buttons. Buttons are secure frames, so
-- in combat this waits for PLAYER_REGEN_ENABLED. Returns false when it waited.
function NC.Rebuild()
    if not row then return true end
    if InCombatLockdown() then
        NC.rebuildPending = true
        return false
    end
    NC.rebuildPending = false
    BuildActive()
    NC.ScanBags()
    Layout()
    NC.ApplyVisibility()
    NC.Update()
    return true
end

-- Key binding labels. The binding itself is a native CLICK binding (Bindings.xml),
-- which is the only way a key can drive a secure button.
_G["BINDING_NAME_CLICK nugsConsumesNext:LeftButton"] = "Use the next missing consumable"

--------------------------------------------------------------------------------
-- nugsSuite: one entry in a plain global, so neither addon needs the other. Which
-- list a character picked and the item ids learned from the bags stay on this side.
--------------------------------------------------------------------------------

local function RegisterSuite()
    _G.nugsSuiteRegistry = _G.nugsSuiteRegistry or {}
    _G.nugsSuiteRegistry[ADDON_NAME] = {
        title   = "nugsConsumes",
        version = NC.version,
        icon    = NC.ICON,
        slash   = "/ncons",
        Open    = function() NC.OpenOptions() end,
        GetDB   = function() return NC.db, NC.defaults end,
        exclude = { itemIDs = true, pick = true },
        -- nugsRaidReady asks these.
        Needed   = function() return NC.Needed() end,
        PointOut = function() return NC.PointOut() end,
    }
end

--------------------------------------------------------------------------------
-- Events
--------------------------------------------------------------------------------

local pending, specDirty = false, false
local function Soon()
    if pending then return end
    pending = true
    C_Timer.After(0.2, function()
        pending = false
        if specDirty then
            specDirty = false
            NC.CheckSpec()
        end
        NC.Update()
    end)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:RegisterEvent("GROUP_ROSTER_UPDATE")
ev:RegisterUnitEvent("UNIT_AURA", "player")
ev:RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player")
ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
if not NC.IS_RETAIL then
    -- Talents spent or reset, and dual spec switched: the list may be another now.
    ev:RegisterEvent("TRAIT_CONFIG_UPDATED")
    ev:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED")
end
ev:SetScript("OnEvent", function(_, event, a1)
    if event == "ADDON_LOADED" then
        if a1 == ADDON_NAME then
            InitDB()
            RegisterSuite()
        end
    elseif event == "PLAYER_LOGIN" then
        NC.ScanBags()
        Build()
        -- Flying, a vehicle, a pet battle: re-decide the row when one starts or ends.
        -- The db is read through NC.db each time, never captured at file scope.
        NC.WatchHide(function() return NC.db.hideWhen end, function() NC.ApplyVisibility() end)
        -- Timers count down without an event: repaint every few seconds.
        -- The talents may not be readable yet at login, so the list is checked too.
        C_Timer.NewTicker(5, function() NC.CheckSpec(); NC.Update() end)
        NC.CheckSpec()
    elseif event == "BAG_UPDATE_DELAYED" then
        NC.ScanBags()
        Soon()
    elseif event == "TRAIT_CONFIG_UPDATED" or event == "ACTIVE_TALENT_GROUP_CHANGED" then
        specDirty = true
        Soon()
    elseif event == "PLAYER_REGEN_ENABLED" and NC.rebuildPending then
        NC.Rebuild()
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA"
        or event == "PLAYER_REGEN_ENABLED" then
        NC.ApplyVisibility()
        specDirty = true
        Soon()
    else
        Soon()
    end
end)

-- Locked: the title goes too, so only the buttons remain. The title is not a
-- secure frame, so this is allowed in combat as well.
function NC.ApplyLock()
    if NC.handle then NC.handle:SetShown(not NC.db.locked) end
end

function NC.SetLocked(locked, quiet)
    NC.db.locked = locked and true or false
    NC.ApplyLock()
    if NC.RefreshOptions then NC.RefreshOptions() end
    if not quiet then
        NC.Print(NC.db.locked and "locked - /ncons to unlock." or "unlocked - drag the title to move it.")
    end
end

function NC.SetShowWhen(key, on)
    NC.db.show[key] = on and true or false
    NC.ApplyVisibility()
    if NC.RefreshOptions then NC.RefreshOptions() end
end

-- One of the "hide while" switches (nugsHide.lua's HIDE_OPTIONS keys). Off is
-- stored as false, not nil, so the default does not fill it back in next login.
function NC.SetHideWhen(key, on)
    NC.db.hideWhen[key] = on and true or false
    if NC.RecheckHide then NC.RecheckHide() end
    NC.ApplyVisibility()
    if NC.RefreshOptions then NC.RefreshOptions() end
end

--------------------------------------------------------------------------------
-- Slash command
--------------------------------------------------------------------------------

SLASH_NUGSCONSUMES1 = "/ncons"
SLASH_NUGSCONSUMES2 = "/nugsconsumes"
SlashCmdList.NUGSCONSUMES = function(msg)
    if not NC.db then return end
    msg = (msg or ""):lower():match("^%s*(%S*)")
    if msg == "" or msg == "options" then
        if not NC.profile or #NC.profile == 0 then
            NC.Print("no consumables list for your class yet - make one on the window's Consumables page.")
        elseif #active == 0 then
            NC.Print("every category is switched off - switch some on, on the window's Consumables page.")
        end
        NC.ToggleOptions()
        return
    end
    if msg == "edit" then
        NC.ToggleEditor()
        return
    end
    if InCombatLockdown() and msg ~= "buffs" and msg ~= "spec" and msg ~= "lock" and msg ~= "unlock" then
        NC.Print("not in combat - try again after.")
        return
    end
    if msg == "lock" or msg == "unlock" then
        NC.SetLocked(msg == "lock")
    elseif msg == "reset" then
        NC.db.point = nil
        NC.PlaceRow()
        NC.Print("moved back to the top of the screen.")
    elseif msg == "spec" then
        -- For checking Spec.lua: the points read, and the list they led to.
        local key, how = NC.ListKey()
        local points = {}
        for _, tree in ipairs(NC.TalentTrees() or {}) do
            points[#points + 1] = ("%s %d"):format(tostring(tree.name), tree.spent)
        end
        NC.Print(("list: %s (%s).  Talents: %s."):format(NC.ListLabel(key), how,
            #points > 0 and table.concat(points, ", ") or "not readable"))
    elseif msg == "buffs" then
        -- For fixing Data.lua: what the client calls every buff that is up now.
        if InCombatLockdown() then NC.Print("buffs can't be listed in combat.") return end
        local n = 0
        for i = 1, 60 do
            local aura = C_UnitAuras.GetAuraDataByIndex and C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
            if not aura then break end
            n = n + 1
            print(("  %s  (%s)"):format(tostring(Plain(aura.name) or "?"), tostring(Plain(aura.spellId) or "?")))
        end
        NC.Print(("%d buffs."):format(n))
    else
        NC.Print("/ncons - options: where it shows, and locking.  /ncons edit - change the lists.")
        NC.Print("/ncons lock | unlock - lock hides the title too (or right-click the title).")
        NC.Print("/ncons reset - move it back.  /ncons buffs - list your buffs and their ids.")
        NC.Print("/ncons spec - which list you have, and why.")
    end
end
