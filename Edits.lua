--------------------------------------------------------------------------------
-- nugsConsumes
-- Copyright (c) 2026 nugs. All Rights Reserved.
-- Unauthorized copying, distribution, or modification is prohibited. See LICENSE.
--------------------------------------------------------------------------------
-- nugsConsumes  -  Edits.lua
-- The player's own changes to a list, made in the editor window. A list is one spec's
-- on Forever and one class's on retail; `class` below is that list's key (NC.ListKey).
--
-- Saved as CHANGES ON TOP OF Data.lua, never as a copy of it, so a list an update
-- improves still reaches someone who has customised theirs:
--
--   nugsConsumesDB.edits[list key] = {
--       add    = { [catKey] = { entry, ... } },   -- added items, after the defaults
--       remove = { [catKey] = { [name] = true } }, -- default items taken out
--       cats   = { { key, label }, ... },         -- categories the player made
--       hide   = { [catKey] = true },             -- default categories taken out
--   }
--   nugsConsumesDB.off[list key] = { [catKey] = true }   -- switched off, kept
--
-- An entry is { name } (an item found by name), { name, item } (from an item link)
-- or { name, aura } (a buff's spell id). Everything here is plain data: the row is
-- rebuilt from it by NC.Rebuild, which waits for the end of combat.
--------------------------------------------------------------------------------

local _, NC = ...

local function ClassEdits(class, create)
    local db = NC.db
    if not db then return nil end
    if type(db.edits) ~= "table" then db.edits = {} end
    local e = db.edits[class]
    if not e and create then
        e = { add = {}, remove = {}, cats = {}, hide = {} }
        db.edits[class] = e
    end
    return e
end

local function Copy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = Copy(v) end
    return out
end

-- 0.6 and older kept one list per class, so changes were saved under the class. They
-- go to the spec that list was for (NC.SPECS' legacy), or to each of the class's lists,
-- as copies: a later change to one must not reach the others. Retail still has one
-- list per class, and nothing to move.
function NC.MigrateEdits()
    local edits = NC.db.edits
    for class, specs in pairs(NC.SPECS or {}) do
        local old = edits[class]
        if old then
            for _, spec in ipairs(specs) do
                if (specs.legacy == nil or specs.legacy == spec.key) and not edits[spec.key] then
                    edits[spec.key] = Copy(old)
                end
            end
            edits[class] = nil
        end
    end
end

-- What a list is called: "Fury warrior".
function NC.ListLabel(key)
    local profile = key and NC.PROFILES[key]
    return profile and profile.label or (UnitClass("player"))
end

-- The list with the player's changes applied. Category tables are copies: Data.lua's
-- tables are shared between lists and never modified.
function NC.MergedProfile(class)
    local base = class and NC.PROFILES[class]
    local e = class and ClassEdits(class, false)
    if not e then return base end
    local out = { label = base and base.label or class }
    local function Add(cat, defaults)
        local key = cat.key
        if e.hide[key] then return end
        local copy = {}
        for k, v in pairs(cat) do copy[k] = v end
        local items = {}
        local removed = e.remove[key] or {}
        for _, entry in ipairs(defaults) do
            if not removed[entry.name] then items[#items + 1] = entry end
        end
        for _, entry in ipairs(e.add[key] or {}) do items[#items + 1] = entry end
        copy.items = items
        -- Nothing left to track: no button.
        -- A class buff has no items at all: it is cast, not carried.
        if #items > 0 or copy.raidBuff or copy.spellBuff then out[#out + 1] = copy end
    end
    for _, cat in ipairs(base or {}) do Add(cat, cat.items) end
    for _, c in ipairs(e.cats) do Add({ key = c.key, label = c.label, custom = true }, {}) end
    return out
end

--------------------------------------------------------------------------------
-- What the player typed: an item link, "item:123", a spell id, or a name.
--------------------------------------------------------------------------------

local function Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

function NC.ParseEntry(text)
    text = (text or ""):match("^%s*(.-)%s*$")
    if text == "" then return nil, "Type an item name, shift-click an item, or enter a buff's spell ID." end
    local itemID = tonumber(text:match("|Hitem:(%d+)") or text:match("^item:(%d+)$"))
    if itemID then
        local name = Plain(C_Item.GetItemNameByID(itemID)) or text:match("%[(.-)%]")
        if not name then return nil, "That item is not known to the client yet - try again in a moment." end
        return { name = name, item = itemID }
    end
    local spellID = tonumber(text:match("^%d+$"))
    if spellID then
        local name = C_Spell and C_Spell.GetSpellName and Plain(C_Spell.GetSpellName(spellID))
        if not name then return nil, ("There is no spell with ID %d."):format(spellID) end
        return { name = name, aura = spellID }
    end
    if text:find("|", 1, true) then return nil, "Only item links can be pasted here." end
    return { name = text }
end

--------------------------------------------------------------------------------
-- Changes. Each returns true, or nil and a message for the editor's status line.
--------------------------------------------------------------------------------

-- Through the editor's view, so a new (still empty) category is found too.
local function FindCat(class, key)
    for _, cat in ipairs(NC.EditableCategories(class)) do
        if cat.key == key then return cat end
    end
end

local function IsDefault(class, key, name)
    for _, cat in ipairs(NC.PROFILES[class] or {}) do
        if cat.key == key then
            for _, entry in ipairs(cat.items) do
                if entry.name == name then return true end
            end
        end
    end
    return false
end

function NC.AddItem(class, key, entry)
    local cat = FindCat(class, key)
    if not cat then return nil, "That category no longer exists." end
    for _, have in ipairs(cat.items) do
        if have.name == entry.name then return nil, entry.name .. " is already in " .. cat.label .. "." end
    end
    local e = ClassEdits(class, true)
    -- A default the player took out comes back in its own place.
    if e.remove[key] and e.remove[key][entry.name] and IsDefault(class, key, entry.name) then
        e.remove[key][entry.name] = nil
    else
        e.add[key] = e.add[key] or {}
        table.insert(e.add[key], entry)
    end
    NC.Rebuild()
    return true
end

function NC.RemoveItem(class, key, name)
    local e = ClassEdits(class, true)
    local added = e.add[key]
    if added then
        for i = #added, 1, -1 do
            if added[i].name == name then table.remove(added, i) end
        end
    end
    if IsDefault(class, key, name) then
        e.remove[key] = e.remove[key] or {}
        e.remove[key][name] = true
    end
    NC.Rebuild()
    return true
end

function NC.AddCategory(class, label)
    label = (label or ""):match("^%s*(.-)%s*$")
    if label == "" then return nil, "Give the new category a name." end
    local e = ClassEdits(class, true)
    local n = 1
    while FindCat(class, "custom" .. n) or e.hide["custom" .. n] do n = n + 1 end
    local key = "custom" .. n
    table.insert(e.cats, { key = key, label = label })
    NC.Rebuild()
    return key
end

function NC.RemoveCategory(class, key)
    local e = ClassEdits(class, true)
    for i = #e.cats, 1, -1 do
        if e.cats[i].key == key then table.remove(e.cats, i) end
    end
    e.add[key], e.remove[key] = nil, nil
    if NC.db.off and NC.db.off[class] then NC.db.off[class][key] = nil end
    for _, cat in ipairs(NC.PROFILES[class] or {}) do
        if cat.key == key then e.hide[key] = true end
    end
    NC.Rebuild()
    return true
end

function NC.ResetClass(class)
    if NC.db and NC.db.edits then NC.db.edits[class] = nil end
    if NC.db and NC.db.off then NC.db.off[class] = nil end
    NC.Rebuild()
    return true
end

--------------------------------------------------------------------------------
-- Tracking switches. A category switched off keeps its items and its place in the
-- editor; it just gets no button. Saved per list, beside the edits:
--   nugsConsumesDB.off[list key] = { [catKey] = true }
--------------------------------------------------------------------------------

function NC.IsTracked(class, key)
    local off = NC.db and NC.db.off and NC.db.off[class]
    return not (off and off[key])
end

function NC.SetTracked(class, key, on)
    if not (NC.db and class and key) then return end
    NC.db.off = NC.db.off or {}
    local off = NC.db.off[class] or {}
    off[key] = (not on) or nil
    NC.db.off[class] = next(off) and off or nil
    NC.Rebuild()
end

-- How many of the list's categories are switched on, and how many there are.
function NC.TrackedCount(class)
    local on, total = 0, 0
    for _, cat in ipairs(NC.EditableCategories(class)) do
        total = total + 1
        if NC.IsTracked(class, cat.key) then on = on + 1 end
    end
    return on, total
end

-- The categories the editor lists: everything in the list, including a category
-- emptied of items (so it can be filled again), but not one taken out.
function NC.EditableCategories(class)
    local e = ClassEdits(class, false)
    local out = {}
    local function Add(cat, defaults)
        if e and e.hide[cat.key] then return end
        local removed = e and e.remove[cat.key] or {}
        local items = {}
        for _, entry in ipairs(defaults) do
            if not removed[entry.name] then items[#items + 1] = entry end
        end
        for _, entry in ipairs(e and e.add[cat.key] or {}) do items[#items + 1] = entry end
        out[#out + 1] = { key = cat.key, label = cat.label, items = items, custom = cat.custom,
                          raidBuff = cat.raidBuff, spellBuff = cat.spellBuff }
    end
    for _, cat in ipairs(NC.PROFILES[class] or {}) do Add(cat, cat.items) end
    for _, c in ipairs(e and e.cats or {}) do Add({ key = c.key, label = c.label, custom = true }, {}) end
    return out
end
