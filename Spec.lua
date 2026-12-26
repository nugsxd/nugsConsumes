--------------------------------------------------------------------------------
-- nugsConsumes
-- Copyright (c) 2026 nugs. All Rights Reserved.
-- Unauthorized copying, distribution, or modification is prohibited. See LICENSE.
--------------------------------------------------------------------------------
-- nugsConsumes  -  Spec.lua
-- Which list this character gets: NC.ListKey(), a key of NC.PROFILES.
--
--   Retail   one list for every class, so the class is the key.
--   Forever  a list per spec. The talent tree with the most points decides, unless
--            the player picked a list by hand. The pick is kept per character and per
--            talent group, so dual spec can have one of each.
--
-- Forever has no "current specialization" in the retail sense, only points in three
-- trees. They are read the way Blizzard's own talent window writes the numbers above
-- the trees (Blizzard_PlayerSpells/Camelot/ClassTalents, RefreshTreeHeaders, 1.60.1):
--   C_SpecializationInfo.GetActiveSpecGroup() -> 1 or 2
--   C_SpecializationInfo.GetCombatConfigIDForSpecGroup(group) -> configID
--   C_Traits.GetConfigInfo(configID).treeIDs[1]
--   C_Traits.GetGroupDisplayInfoByTreeID(treeID) -> the three trees, left to right
--   C_Traits.GetGroupCurrencyInfo(configID, groupIDs) -> currencyInfos[1].spent
--------------------------------------------------------------------------------

local _, NC = ...

local function Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

local function PlayerClass()
    local _, class = UnitClass("player")
    return class
end

-- This class's lists, or nil (retail; a class Forever does not have).
function NC.Specs()
    return NC.SPECS and NC.SPECS[PlayerClass()]
end

local function TalentGroup()
    local S = C_SpecializationInfo
    if not (S and S.GetActiveSpecGroup) then return 1 end
    local ok, group = pcall(S.GetActiveSpecGroup)
    return ok and Plain(group) or 1
end

-- { { name, spent }, ... } left to right, or nil while the client has no answer.
local function ReadTrees()
    local S, T = C_SpecializationInfo, C_Traits
    local configID = S.GetCombatConfigIDForSpecGroup(TalentGroup())
    local info = configID and T.GetConfigInfo(configID)
    local treeID = info and info.treeIDs and info.treeIDs[1]
    if not treeID then return nil end
    local trees, ids, at = {}, {}, {}
    for i, d in ipairs(T.GetGroupDisplayInfoByTreeID(treeID) or {}) do
        trees[i] = { name = Plain(d.displayName), spent = 0 }
        ids[i] = d.groupID
        at[d.groupID] = trees[i]
    end
    if #trees == 0 then return nil end
    for _, g in ipairs(T.GetGroupCurrencyInfo(configID, ids) or {}) do
        local tree, currency = at[g.traitNodeGroupID], g.currencyInfos and g.currencyInfos[1]
        if tree and currency then tree.spent = Plain(currency.spent) or 0 end
    end
    return trees
end

function NC.TalentTrees()
    if not (C_SpecializationInfo and C_SpecializationInfo.GetCombatConfigIDForSpecGroup
            and C_Traits and C_Traits.GetGroupDisplayInfoByTreeID and C_Traits.GetGroupCurrencyInfo) then
        return nil
    end
    local ok, trees = pcall(ReadTrees)
    return ok and trees or nil
end

-- The list the talents call for, or nil with no points spent (or none readable yet).
function NC.SpecFromTalents()
    local specs = NC.Specs()
    local trees = specs and NC.TalentTrees()
    if not trees then return nil end
    local best, most = nil, 0
    for i, tree in ipairs(trees) do
        if tree.spent > most then best, most = i, tree.spent end
    end
    if not best then return nil end
    -- By the tree's name where it is in English, by its place otherwise.
    for _, spec in ipairs(specs) do
        if spec.name == trees[best].name then return spec.key end
    end
    for _, spec in ipairs(specs) do
        if spec.tree == best then return spec.key end
    end
end

--------------------------------------------------------------------------------
-- The player's pick:  nugsConsumesDB.pick["Name-Realm"][talent group] = list key
--------------------------------------------------------------------------------

local function Character()
    return (Plain(UnitName("player")) or "?") .. "-" .. (GetRealmName and Plain(GetRealmName()) or "?")
end

function NC.PickedList()
    local mine = NC.db and NC.db.pick and NC.db.pick[Character()]
    local key = mine and mine[TalentGroup()]
    -- A key from another class or an older version is no pick at all.
    for _, spec in ipairs(NC.Specs() or {}) do
        if spec.key == key then return key end
    end
    return nil
end

-- key nil: back to following the talents.
function NC.PickList(key)
    if not NC.db then return end
    NC.db.pick = NC.db.pick or {}
    local who = Character()
    NC.db.pick[who] = NC.db.pick[who] or {}
    NC.db.pick[who][TalentGroup()] = key
    NC.CheckSpec()
end

-- The key, and how it was arrived at: "picked", "talents", "default" or "class".
function NC.ListKey()
    local specs = NC.Specs()
    if not specs then return PlayerClass(), "class" end
    local key = NC.PickedList()
    if key then return key, "picked" end
    key = NC.SpecFromTalents()
    if key then return key, "talents" end
    return specs.default, "default"
end

-- Switch lists if the talents, the talent group or the pick now call for another.
-- In combat NC.Rebuild waits, and reads the key again when it runs.
function NC.CheckSpec()
    local key, how = NC.ListKey()
    if key ~= NC.listKey then
        NC.Rebuild()
    end
    if key ~= NC.shownKey or how ~= NC.listHow then
        NC.shownKey, NC.listHow = key, how
        if NC.RefreshOptions then NC.RefreshOptions() end
    end
end
