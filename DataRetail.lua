--------------------------------------------------------------------------------
-- nugsConsumes
-- Copyright (c) 2026 nugs. All Rights Reserved.
-- Unauthorized copying, distribution, or modification is prohibited. See LICENSE.
--------------------------------------------------------------------------------
-- nugsConsumes  -  DataRetail.lua
-- Which client this is, and the retail list. Loaded first of the data files.
--
-- Retail is one list for every class (the user's choice, 2026-12-14): flask, food,
-- augment rune, a weapon oil or stone per weapon hand (and a rogue's lethal and
-- non-lethal poison), then the six raid buffs. A
-- raid buff shows only when a class that casts it is in the group (or you are that
-- class), so a group with no mage never nags for Arcane Intellect.
--
-- Item and buff ids are facts for the Midnight client (12.0 / 12.1), cross-checked
-- against a retail buff addon's data. Each list is best first: a click uses the
-- first one in the bags.
--
-- Category flags beyond Data.lua's:
--   auras      buff spell ids, any of which satisfies the category (a flask's buff
--              id differs per flask and per quality, so the category names them all)
--   buffIcons  buff icons that satisfy it: every Well Fed buff shares one icon
--   skipRace   a race that never needs it (an Earthen dwarf is always Well Fed)
--   skipIfKnown spells that make it pointless: a shaman's imbue or a paladin's rite
--              takes the weapon's temporary-enchant slot, so no oil goes on
--   raidBuff   { class, cast, auras }: a class buff. Shown when a caster of it is in
--              the group and you, or (when you are the caster) anyone, lacks it.
--              Your click casts it when it is yours to cast.
--   spellBuff  { class, spells, needTwoIfKnown }: a buff you cast on yourself (rogue
--              poisons). Up when one of spells' buffs is up, or two when you know
--              needTwoIfKnown. A click casts the best one known.
-- Item flag:
--   fits       "edged", "blunt" or "ranged"
--------------------------------------------------------------------------------

local _, NC = ...

-- Forever's interface number is 16001, retail's 120000 and up.
local toc = GetBuildInfo and select(4, GetBuildInfo())
NC.IS_RETAIL = type(toc) == "number" and toc >= 20000

NC.PROFILES = {}
if not NC.IS_RETAIL then return end

local FLASK = {
    key = "flask", label = "Flask",
    auras = {
        1235111, 1235110, 1235108, 1235057, 1239355,        -- Midnight
        432021, 431971, 431972, 431973, 431974, 432473,     -- The War Within
    },
    items = {
        -- A fleeting flask (from a cauldron) is free, so it goes first. Of each, the
        -- higher rank before the lower.
        { name = "Fleeting Flask of the Shattered Sun",        item = 245929 },
        { name = "Fleeting Flask of the Shattered Sun",        item = 245928 },
        { name = "Fleeting Flask of the Blood Knights",        item = 245931 },
        { name = "Fleeting Flask of the Blood Knights",        item = 245930 },
        { name = "Fleeting Flask of the Magisters",            item = 245933 },
        { name = "Fleeting Flask of the Magisters",            item = 245932 },
        { name = "Fleeting Flask of Thalassian Resistance",    item = 245926 },
        { name = "Fleeting Flask of Thalassian Resistance",    item = 245927 },
        { name = "Flask of the Shattered Sun",                 item = 241326 },
        { name = "Flask of the Shattered Sun",                 item = 241327 },
        { name = "Flask of the Blood Knights",                 item = 241324 },
        { name = "Flask of the Blood Knights",                 item = 241325 },
        { name = "Flask of the Magisters",                     item = 241322 },
        { name = "Flask of the Magisters",                     item = 241323 },
        { name = "Flask of Thalassian Resistance",             item = 241320 },
        { name = "Flask of Thalassian Resistance",             item = 241321 },
    },
}

-- Midnight food that gives Well Fed, best first: high primary stat, high secondary,
-- mid primary, two secondaries, one secondary, low primary. The hearty kind (the
-- buff survives death) before the plain one. Feasts are left out: a click must
-- never set one down by surprise.
local FOOD = {
    key = "food", label = "Food", food = true,
    buffNames = { "Well Fed" }, buffIcons = { 136000 }, skipRace = "EarthenDwarf",
    items = {
        { name = "Hearty Impossibly Royal Roast", item = 268679 },
        { name = "Impossibly Royal Roast",        item = 255847 },
        { name = "Hearty Royal Roast",            item = 242747 },
        { name = "Royal Roast",                   item = 242275 },
        { name = "Venom-Spiced Cutlets",          item = 275258 },
        { name = "Puffer Plate",                  item = 275260 },
        { name = "Sweet-And-Sour Skewers",        item = 275261 },
        { name = "Hearty Flora Frenzy",           item = 267000 },
        { name = "Flora Frenzy",                  item = 255848 },
        { name = "Hearty Quel'dorei Medley",      item = 242744 },
        { name = "Quel'dorei Medley",             item = 242272 },
        { name = "Hearty Blooming Feast",         item = 242745 },
        { name = "Blooming Feast",                item = 242273 },
        { name = "Hearty Champion's Bento",       item = 242746 },
        { name = "Champion's Bento",              item = 242274 },
        { name = "Hearty Rootland Surprise",      item = 242751 },
        { name = "Baked Lucky Loa",               item = 242279 },
        { name = "Hearty Twilight Angler's Medley", item = 242760 },
        { name = "Twilight Angler's Medley",      item = 242288 },
        { name = "Hearty Spellfire Filet",        item = 242761 },
        { name = "Spellfire Filet",               item = 242289 },
        { name = "Hearty Wise Tails",             item = 242762 },
        { name = "Wise Tails",                    item = 242290 },
        { name = "Hearty Fried Bloomtail",        item = 242763 },
        { name = "Fried Bloomtail",               item = 242291 },
        { name = "Hearty Eversong Pudding",       item = 242764 },
        { name = "Eversong Pudding",              item = 242292 },
        { name = "Hearty Sunwell Delight",        item = 242765 },
        { name = "Sunwell Delight",               item = 242293 },
        { name = "Hearty Hearthflame Supper",     item = 242767 },
        { name = "Hearthflame Supper",            item = 242295 },
        { name = "Hearty Bloodthistle-Wrapped Cutlets", item = 242768 },
        { name = "Bloodthistle-wrapped Cutlets",  item = 242296 },
        { name = "Hearty Spiced Biscuits",        item = 242771 },
        { name = "Spiced Biscuits",               item = 242304 },
        { name = "Hearty Silvermoon Standard",    item = 242772 },
        { name = "Silvermoon Standard",           item = 242305 },
        { name = "Hearty Forager's Medley",       item = 242773 },
        { name = "Forager's Medley",              item = 242306 },
        { name = "Hearty Quick Sandwich",         item = 242774 },
        { name = "Quick Sandwich",                item = 242307 },
        { name = "Hearty Portable Snack",         item = 242775 },
        { name = "Portable Snack",                item = 242308 },
        { name = "Hearty Farstrider Rations",     item = 242776 },
        { name = "Farstrider Rations",            item = 242309 },
        { name = "Hearty Braised Blood Hunter",   item = 242748 },
        { name = "Braised Blood Hunter",          item = 242276 },
        { name = "Hearty Crimson Calamari",       item = 242749 },
        { name = "Crimson Calamari",              item = 242277 },
        { name = "Hearty Tasty Smoked Tetra",     item = 242750 },
        { name = "Tasty Smoked Tetra",            item = 242278 },
        { name = "Hearty Buttered Root Crab",     item = 242752 },
        { name = "Buttered Root Crab",            item = 242280 },
        { name = "Hearty Glitter Skewers",        item = 242753 },
        { name = "Glitter Skewers",               item = 242281 },
        { name = "Hearty Null and Void Plate",    item = 242754 },
        { name = "Null and Void Plate",           item = 242282 },
        { name = "Hearty Sun-Seared Lumifin",     item = 242755 },
        { name = "Sun-Seared Lumifin",            item = 242283 },
        { name = "Hearty Void-Kissed Fish Rolls", item = 242756 },
        { name = "Void-Kissed Fish Rolls",        item = 242284 },
        { name = "Hearty Warped Wise Wings",      item = 242757 },
        { name = "Warped Wise Wings",             item = 242285 },
        { name = "Hearty Fel-Kissed Filet",       item = 242758 },
        { name = "Fel-Kissed Filet",              item = 242286 },
        { name = "Hearty Arcano Cutlets",         item = 242759 },
        { name = "Arcano Cutlets",                item = 242287 },
        { name = "Hearty Felberry Figs",          item = 242766 },
        { name = "Felberry Figs",                 item = 242294 },
        { name = "Hearty Bloom Skewers",          item = 242769 },
        { name = "Bloom Skewers",                 item = 242302 },
        { name = "Hearty Mana-Infused Stew",      item = 242770 },
        { name = "Mana-Infused Stew",             item = 242303 },
    },
}

local RUNE = {
    key = "rune", label = "Augment rune",
    auras = { 1264426, 1295329, 1234969, 1242347, 453250, 393438, 347901 },
    items = {
        -- Tidesworn is conjured and free; Ethereal never runs out.
        { name = "Tidesworn Augment Rune",   item = 274797 },
        { name = "Ethereal Augment Rune",    item = 243191 },
        { name = "Void-Touched Augment Rune", item = 259085 },
        { name = "Soulgorged Augment Rune",  item = 246492 },
        { name = "Crystallized Augment Rune", item = 224572 },
    },
}

-- An imbue or a rite owns the weapon's temporary-enchant slot.
local IMBUES = {
    382021, 318038, 33757,  -- Earthliving, Flametongue, Windfury Weapon
    433583, 433568,         -- Rite of Adjuration, Rite of Sanctification
}

local function WeaponItems()
    return {
        { name = "Thalassian Phoenix Oil",   item = 243734 },
        { name = "Thalassian Phoenix Oil",   item = 243733 },
        { name = "Refulgent Whetstone",      item = 237371, fits = "edged" },
        { name = "Refulgent Whetstone",      item = 237370, fits = "edged" },
        { name = "Refulgent Weightstone",    item = 237369, fits = "blunt" },
        { name = "Refulgent Weightstone",    item = 237367, fits = "blunt" },
        { name = "Smuggler's Enchanted Edge", item = 243738 },
        { name = "Smuggler's Enchanted Edge", item = 243737 },
        { name = "Oil of Dawn",              item = 243736 },
        { name = "Oil of Dawn",              item = 243735 },
        { name = "Laced Zoomshots",          item = 257750, fits = "ranged" },
        { name = "Laced Zoomshots",          item = 257749, fits = "ranged" },
        { name = "Weighted Boomshots",       item = 257752, fits = "ranged" },
        { name = "Weighted Boomshots",       item = 257751, fits = "ranged" },
    }
end

local MAINHAND = {
    key = "mainhand", label = "Main-hand oil", weapon = 0, slot = 16, enchant = "temp",
    skipIfKnown = IMBUES, items = WeaponItems(),
}
local OFFHAND = {
    key = "offhand", label = "Off-hand oil", weapon = 1, slot = 17, enchant = "temp",
    skipIfKnown = IMBUES, items = WeaponItems(),
}

-- Rogue poisons. On retail a poison is a spell that puts a buff on the rogue, not an
-- item and not a weapon enchant, so GetWeaponEnchantInfo never sees it. The buff id is
-- the spell id. Best first: a click casts the first one known that is not up (or
-- refreshes the one that is running out). Dragon-Tempered Blades lets two of each
-- kind be up at once, and then both are wanted.
local DRAGON_TEMPERED_BLADES = 381801
local LETHAL = {
    key = "lethal", label = "Lethal poison", items = {},
    spellBuff = { class = "ROGUE", needTwoIfKnown = DRAGON_TEMPERED_BLADES, spells = {
        2823,     -- Deadly Poison
        381664,   -- Amplifying Poison
        315584,   -- Instant Poison
        8679,     -- Wound Poison
    } },
}
local NONLETHAL = {
    key = "nonlethal", label = "Non-lethal poison", items = {},
    spellBuff = { class = "ROGUE", needTwoIfKnown = DRAGON_TEMPERED_BLADES, spells = {
        381637,   -- Atrophic Poison
        5761,     -- Numbing Poison
        3408,     -- Crippling Poison
    } },
}

local function RaidBuff(key, label, class, cast, auras)
    return { key = key, label = label, items = {},
             raidBuff = { class = class, cast = cast, auras = auras } }
end

local RAID_BUFFS = {
    RaidBuff("intellect", "Arcane Intellect", "MAGE", 1459, { 1459, 432778 }),
    RaidBuff("fortitude", "Power Word: Fortitude", "PRIEST", 21562, { 21562 }),
    RaidBuff("shout", "Battle Shout", "WARRIOR", 6673, { 6673 }),
    RaidBuff("wild", "Mark of the Wild", "DRUID", 1126, { 1126, 432661 }),
    RaidBuff("skyfury", "Skyfury", "SHAMAN", 462854, { 462854 }),
    RaidBuff("bronze", "Blessing of the Bronze", "EVOKER", 364342, {
        381732, 381741, 381746, 381748, 381749, 381750, 381751,
        381752, 381753, 381754, 381756, 381757, 381758,
    }),
}

-- One list for every class; the editor still keeps each class's changes apart.
local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN",
                  "MAGE", "WARLOCK", "MONK", "DRUID", "DEMONHUNTER", "EVOKER" }
for _, class in ipairs(CLASSES) do
    local list = { label = "Retail", FLASK, FOOD, RUNE, MAINHAND, OFFHAND }
    if class == "ROGUE" then
        list[#list + 1] = LETHAL
        list[#list + 1] = NONLETHAL
    end
    for _, buff in ipairs(RAID_BUFFS) do list[#list + 1] = buff end
    NC.PROFILES[class] = list
end
