--------------------------------------------------------------------------------
-- nugsConsumes
-- Copyright (c) 2026 nugs. All Rights Reserved.
-- Unauthorized copying, distribution, or modification is prohibited. See LICENSE.
--------------------------------------------------------------------------------
-- nugsConsumes  -  Data.lua
-- The consumables to keep up on Forever, per spec, one category per button, best
-- first. Any ONE buff from a category satisfies it; a click uses the best one in the
-- bags. Which list a character gets is decided by Spec.lua.
--
-- Where the lists come from:
--   * Rogue, feral (cat) and fury: the user's raid sheets, 2026-12-09.
--   * Every other spec: Wowhead's Forever "Enchants & Consumables" guide for that
--     spec, read 2026-12-15.
-- The user's rule for the first three holds for all of them: no Blasted Lands buffs,
-- potions, runes, healthstones, explosives or energy regeneration. Also left out:
--   * elixirs a guide gives only for when a class buff is missing (they do not stack
--     with it);
--   * a mage's Scroll of Cat Familiar: whether the pet leaves a buff on the player is
--     not known, and a button that never clears is worse than none;
--   * spell damage elixirs on warriors, there only to feed Dragonbreath Chili.
--
-- Item and buff ids are the Forever client's, from Wowhead's Forever item pages and
-- cross-checked against a Forever-supporting addon's data; none is guessed. An item
-- without an id (one the player adds by name) is found by NAME in the bags, and its
-- buff by asking the client for the item's own spell (C_Item.GetItemSpell).
--
--   name   item name, exactly as in game - always present, and what edits refer to
--   item   item id, when known
--   aura   the buff's spell id, when known
--
-- Category flags:
--   buffNames  extra buff names that satisfy it (every food buff is "Well Fed")
--   food       the item's own spell is the eating, not the buff - never ask it
--   weapon     a weapon enchant, read with C_Item.GetWeaponEnchantInfo (0 main
--              hand, 1 off hand); `slot` is the inventory slot /use targets.
--              Skipped while no weapon is in that slot (a shield is not a weapon).
--   enchant    which of the weapon's two enchant slots: "imbue" (poisons, warlock
--              stones, imbue scrolls) or "temp" (stones, oils). Forever keeps both on
--              one weapon at once and reports them separately by enchantType, so a
--              poison and a stone are tracked as two categories.
--   staffOnly  only with a staff in that slot (the imbue scrolls)
--
-- Item flag:
--   fits       "edged" or "blunt": a sharpening stone only goes on a blade, a
--              weightstone only on a blunt weapon. The click skips one that does not
--              fit what is equipped (and allows both for a weapon of neither kind).

--------------------------------------------------------------------------------

local _, NC = ...

-- NC.PROFILES is made by DataRetail.lua, which loads first and holds the retail
-- list. Everything up to the end of this block is the Forever lists.
if not NC.IS_RETAIL then

--------------------------------------------------------------------------------
-- Items
--------------------------------------------------------------------------------

local function I(name, item, aura, fits)
    return { name = name, item = item, aura = aura, fits = fits }
end

-- Flasks
local TITANS     = I("Flask of the Titans",           13510,  17626)
local WISDOM     = I("Flask of Distilled Wisdom",     13511,  17627)
local SUPREME    = I("Flask of Supreme Power",        13512,  17628)
local CHROMATIC  = I("Flask of Chromatic Resistance", 13513,  17629)
local ACCURACY   = I("Flask of Natural Accuracy",     274273, 1293740)
local AGGRESSION = I("Flask of Natural Aggression",   274274, 1293741)
local PRECISION  = I("Flask of Natural Precision",    274275, 1293742)
local SWIFTNESS  = I("Flask of Natural Swiftness",    274276, 1293743)

-- Elixirs and jujus
local MONGOOSE          = I("Elixir of the Mongoose",        13452,  17538)
local GREATER_AGILITY   = I("Elixir of Greater Agility",     9187,   11334)
local CUNNING           = I("Elixir of Cunning",             250328, 1250918)
local JUJU_POWER        = I("Juju Power",                    12451,  16323)
local GREATER_STRENGTH  = I("Elixir of Greater Strength",    9206,   11405)
local GRIZZLY           = I("Elixir of the Grizzly",         250351, 1250986)
local JUJU_MIGHT        = I("Juju Might",                    12460,  16329)
local WINTERFALL        = I("Winterfall Firewater",          12820,  17038)
local DISTILLED         = I("Distilled Firewater",           246948, 17038)
local MINOR_FORCE       = I("Elixir of Minor Force",         247755, 1245249)
local BOGLING_ROOT      = I("Bogling Root",                  5206,   5665)
local PHALANX           = I("Elixir of the Phalanx",         250329, 1250920)
local GREATER_FORTITUDE = I("Elixir of Greater Fortitude",   250335, 1250931)
local TROLLS_BLOOD      = I("Troll's Blood Elixir",          3826,   3223)
local WICKED_REGEN      = I("Elixir of Wicked Regeneration", 250336, 1250932)
local GREATER_MAGEBLOOD = I("Greater Mageblood Elixir",      250341, 1250948)
local MAGEBLOOD         = I("Mageblood Elixir",              20007,  24363)
local GREATER_ARCANE    = I("Greater Arcane Elixir",         13454,  17539)
local ARCANE            = I("Arcane Elixir",                 9155,   11390)
local HOLY_POWER        = I("Elixir of Holy Power",          21546,  1310077)
local NATURE_POWER      = I("Elixir of Nature Power",        250343, 1250972)
local FIRE_POWER        = I("Elixir of Fire Power",          6373,   7844)
local SHADOW_POWER      = I("Elixir of Shadow Power",        9264,   11474)
local CLERICS           = I("Greater Cleric's Elixir",       250333, 1250926)
local OWL               = I("Elixir of the Owl",             250337, 1250940)
local SAGES             = I("Elixir of Sages",               250338, 1250941)
local WHALE             = I("Elixir of the Whale",           250348, 1250981)
local GIFT_OF_ARTHAS    = I("Gift of Arthas",                9088,   11371)
local PROTECTION_IV     = I("Scroll of Protection IV",       10305,  12175)

-- Alcohol
local KREEGS      = I("Kreeg's Stout Beatdown",       18284,  22790)
local BLACK_LABEL = I("Rumsey Rum Black Label",       21151,  25804)
local WARMED_RUM  = I("Warmed Rumsey Rum with Cream", 227286, 460332)
local GREEN_GROG  = I("Gordok Green Grog",            18269,  22789)
local RUM_DARK    = I("Rumsey Rum Dark",              21114,  25722)

-- Weapon stones, oils and imbues
local SHARPENING       = I("Dense Sharpening Stone", 12404, nil, "edged")
local WEIGHTSTONE      = I("Dense Weightstone",      12643, nil, "blunt")
local FROST_OIL        = I("Frost Oil",              3829)
local SHADOW_OIL       = I("Shadow Oil",             3824)
local MANA_OIL         = I("Lesser Mana Oil",        20747)
local LESSER_WIZARD    = I("Lesser Wizard Oil",      20746)
local WIZARD_OIL       = I("Wizard Oil",             20750)
local BRILLIANT_WIZARD = I("Brilliant Wizard Oil",   20749)
local SPELLSTONE       = I("Major Spellstone",       13603)
local GREATER_SPELLSTONE = I("Greater Spellstone",   13602)
local FIRESTONE        = I("Major Firestone",        13701)
-- The scrolls' own spell ids too: should one show as a buff instead of a weapon
-- enchant, it is recognised either way.
local IMBUE_PRECISION  = I("Scroll of Imbue Precision",     277502, 1302310)
local IMBUE_FLAME      = I("Scroll of Imbue Greater Flame", 277500, 1302311)

-- Food. Every one of these gives "Well Fed".
local SALMON      = I("Poached Sunscale Salmon", 13932)   -- attack power
local MIGHTFISH   = I("Mightfish Steak",         13934)
local FLANK       = I("Flank au Poivre",         250069)  -- agility
local SWIFTSTRIKE = I("Swiftstrike Steak",       250072)
local BRUSCITTI   = I("Bear Bruscitti",          250070)  -- strength
local STAG_STEAK  = I("Steaming Stag Steak",     250071)
local DUMPLINGS   = I("Smoked Desert Dumplings", 20452)
local SLIDERS     = I("Savory Stag Sliders",     250065)
local LINGUINE    = I("Clam Linguine",           250081)  -- stamina
local TURTLE_STEW = I("Savory Turtle Stew",      250068)
local CHOWDER     = I("Undermine Clam Chowder",  16766)
local SAUSAGE     = I("Spider Sausage",          17222)
local LOBSTER     = I("Lobster Stew",            13933)   -- spell damage
local BAKED       = I("Baked Salmon",            13935)
local YELLOWTAIL  = I("Spotted Yellowtail",      6887)
local HACHEE      = I("Bat Hachee",              250067)  -- intellect
local SAGES_TEA   = I("Sage's Tea",              249870)  -- healing
local SMOOTHIE    = I("Wicked Smoothie",         249876)  -- spirit

--------------------------------------------------------------------------------
-- Categories. Tables may be shared between lists: nothing modifies them (Edits.lua
-- copies). A category's key is what saved edits refer to - never rename one.
--------------------------------------------------------------------------------

local function Cat(key, label, ...)
    return { key = key, label = label, items = { ... } }
end

local function Flask(...) return Cat("flask", "Flask", ...) end

local function Food(...)
    local cat = Cat("food", "Food", ...)
    cat.buffNames, cat.food = { "Well Fed" }, true
    return cat
end

-- hand: 0 main, 1 off. enchant: "imbue" or "temp".
local function Weapon(key, label, hand, enchant, ...)
    local cat = Cat(key, label, ...)
    cat.weapon, cat.slot, cat.enchant = hand, 16 + hand, enchant
    return cat
end

local function Oil(...) return Weapon("weapon", "Weapon oil", 0, "temp", ...) end

local AGILITY       = Cat("agility", "Agility", MONGOOSE, GREATER_AGILITY)
local STRENGTH      = Cat("strength", "Strength", JUJU_POWER, GREATER_STRENGTH)
local ATTACK_POWER  = Cat("ap", "Attack Power", JUJU_MIGHT, WINTERFALL, DISTILLED)
local HEALTH        = Cat("hp", "Health / armor", PHALANX, GREATER_FORTITUDE)
local PHYSICAL      = Cat("physical", "Physical damage", MINOR_FORCE, BOGLING_ROOT)
local HEALTH_REGEN  = Cat("regen", "Health regeneration", TROLLS_BLOOD)
local MP5           = Cat("mp5", "MP5", GREATER_MAGEBLOOD, MAGEBLOOD)
local SPELL_POWER   = Cat("spell", "Spell Power", GREATER_ARCANE, ARCANE)
local HOLY          = Cat("holy", "Holy damage", HOLY_POWER)
local NATURE        = Cat("nature", "Nature damage", NATURE_POWER)
local FIRE          = Cat("fire", "Fire damage", FIRE_POWER)
local SHADOW        = Cat("shadow", "Shadow damage", SHADOW_POWER)
local HEALING       = Cat("healing", "Healing", CLERICS)
-- The elixirs' 2% crit does not stack with another's, so any one of them will do.
local CRIT_INT      = Cat("crit", "Crit (2%)", OWL, SAGES, WHALE)
local CRIT_SPIRIT   = Cat("crit", "Crit (2%)", WHALE, SAGES, OWL)
local CRIT_ANY      = Cat("crit", "Crit (2%)", OWL, SAGES, WHALE, GRIZZLY, MONGOOSE)
local DRINK_STAMINA = Cat("alcohol", "Alcohol", BLACK_LABEL, WARMED_RUM, GREEN_GROG, RUM_DARK)
local DRINK_SPIRIT  = Cat("alcohol", "Alcohol", KREEGS)
local DRINK_HEALER  = Cat("alcohol", "Alcohol", KREEGS, BLACK_LABEL, GREEN_GROG)
local ARTHAS        = Cat("arthas", "Gift of Arthas", GIFT_OF_ARTHAS)
local SCROLL_ARMOR  = Cat("scroll", "Armor scroll", PROTECTION_IV)

local CHILI = Cat("chili", "Dragonbreath Chili", I("Dragonbreath Chili", 12217, 15852))
CHILI.food = true

local CASTER_FOOD = Food(LOBSTER, BAKED)
local HEALER_FOOD = Food(SAGES_TEA, SMOOTHIE)

--------------------------------------------------------------------------------
-- Lists
--------------------------------------------------------------------------------

local P = NC.PROFILES

-- Rogue: one sheet, and Wowhead gives its three specs the same table. Each spec still
-- has a list of its own, so the player can make them differ.
local function Rogue(label)
    return {
        label = label,
        AGILITY, STRENGTH, ATTACK_POWER,
        Flask(PRECISION, AGGRESSION, ACCURACY, SWIFTNESS, TITANS),
        Food(SALMON, MIGHTFISH, FLANK, SWIFTSTRIKE),
        CHILI,
        Weapon("mainhand", "Main-hand poison", 0, "imbue", I("Instant Poison VI", 8928)),
        Weapon("offhand", "Off-hand poison", 1, "imbue", I("Deadly Poison IV", 8985)),
        -- In addition to the poison, not instead of it.
        Weapon("mhstone", "Main-hand stone", 0, "temp", SHARPENING, WEIGHTSTONE),
        Weapon("ohstone", "Off-hand stone", 1, "temp", SHARPENING, WEIGHTSTONE),
        Cat("stamina", "Stamina", GREATER_FORTITUDE, PHALANX),
    }
end
P.ROGUE_ASSASSINATION = Rogue("Assassination rogue")
P.ROGUE_COMBAT        = Rogue("Combat rogue")
P.ROGUE_SUBTLETY      = Rogue("Subtlety rogue")

-- Tank and arms strength/agility: the guides give two alternatives.
local STRENGTH_TANK = Cat("strength", "Strength", JUJU_POWER, GREATER_STRENGTH, GRIZZLY)
local AGILITY_TANK  = Cat("agility", "Agility", MONGOOSE, GREATER_AGILITY, CUNNING)

P.DRUID_BALANCE = {
    label = "Balance druid",
    Flask(SUPREME, ACCURACY, AGGRESSION, SWIFTNESS),
    SPELL_POWER, NATURE, CRIT_INT, MP5,
    Oil(WIZARD_OIL, LESSER_WIZARD),
    Food(BAKED, LOBSTER),
}
P.DRUID_CAT = {
    label = "Feral druid (cat)",
    AGILITY, STRENGTH,
    Cat("ap", "Attack Power", JUJU_MIGHT, WINTERFALL),
    Flask(TITANS),
    MP5,
    Cat("hp", "HP", PHALANX, GREATER_FORTITUDE),
    -- Weightstone for a blunt weapon, sharpening stone for an edged one: both are
    -- listed as best, and the click uses whichever is carried.
    Weapon("weapon", "Weapon buff", 0, "temp", WEIGHTSTONE, SHARPENING, FROST_OIL),
    Food(SWIFTSTRIKE, FLANK, BRUSCITTI, STAG_STEAK, DUMPLINGS),
    CHILI,
}
P.DRUID_BEAR = {
    label = "Feral druid (bear)",
    Flask(TITANS, PRECISION, CHROMATIC),
    HEALTH, STRENGTH_TANK, AGILITY_TANK, ATTACK_POWER, PHYSICAL, ARTHAS,
    Cat("mp5", "MP5", GREATER_MAGEBLOOD, WICKED_REGEN),
    Weapon("weapon", "Weapon stone", 0, "temp", WEIGHTSTONE, SHARPENING),
    Food(LINGUINE, TURTLE_STEW, BRUSCITTI, STAG_STEAK),
    CHILI, DRINK_STAMINA,
}

local function RestoHealer(label)
    return {
        label = label,
        Flask(WISDOM, AGGRESSION, SWIFTNESS),
        MP5, HEALING, CRIT_SPIRIT, HEALTH, HEALTH_REGEN,
        Oil(MANA_OIL, WIZARD_OIL),
        HEALER_FOOD, DRINK_HEALER,
    }
end
P.DRUID_RESTORATION = RestoHealer("Restoration druid")

P.WARRIOR_ARMS = {
    label = "Arms warrior",
    Flask(TITANS),
    STRENGTH_TANK, AGILITY_TANK, ATTACK_POWER, HEALTH, PHYSICAL, HEALTH_REGEN,
    Weapon("mainhand", "Main-hand stone", 0, "temp", SHARPENING, WEIGHTSTONE, FROST_OIL, SHADOW_OIL),
    Food(DUMPLINGS, BRUSCITTI, STAG_STEAK, SLIDERS),
    CHILI, DRINK_STAMINA,
}
-- Fury (dual wield). Left out on purpose: Blasted Lands buffs, combat potions,
-- engineering items, health consumables. The sheet's flask is Titans; Wowhead's is
-- Natural Aggression, so that one counts too.
P.WARRIOR_FURY = {
    label = "Fury warrior",
    Flask(TITANS, AGGRESSION),
    STRENGTH, AGILITY,
    Cat("ap", "Attack Power", JUJU_MIGHT),
    Cat("hp", "Health / armor", PHALANX),
    Cat("physical", "Physical damage", MINOR_FORCE),
    Weapon("mainhand", "Main-hand stone", 0, "temp", SHARPENING, WEIGHTSTONE),
    Weapon("offhand", "Off-hand stone", 1, "temp", SHARPENING, WEIGHTSTONE),
    Food(DUMPLINGS, STAG_STEAK, BRUSCITTI),
    CHILI,
}
P.WARRIOR_PROTECTION = {
    label = "Protection warrior",
    Flask(PRECISION, TITANS, CHROMATIC),
    HEALTH, STRENGTH_TANK, AGILITY_TANK, ATTACK_POWER, PHYSICAL, ARTHAS, HEALTH_REGEN,
    Weapon("mainhand", "Main-hand stone", 0, "temp", SHARPENING, WEIGHTSTONE, FROST_OIL, SHADOW_OIL),
    Food(LINGUINE, TURTLE_STEW, BRUSCITTI, STAG_STEAK, CHOWDER, SAUSAGE, SLIDERS),
    CHILI, DRINK_STAMINA,
}

P.PALADIN_HOLY = {
    label = "Holy paladin",
    Flask(WISDOM),
    HEALING, MP5, CRIT_INT,
    Oil(MANA_OIL),
    HEALER_FOOD,
}
P.PALADIN_PROTECTION = {
    label = "Protection paladin",
    Flask(TITANS, PRECISION, SUPREME, CHROMATIC),
    HEALTH, SPELL_POWER, HOLY, STRENGTH_TANK, AGILITY_TANK, ATTACK_POWER, PHYSICAL, ARTHAS,
    Cat("mp5", "MP5", GREATER_MAGEBLOOD, WICKED_REGEN),
    Oil(FROST_OIL, SHADOW_OIL, WIZARD_OIL),
    Food(LINGUINE, TURTLE_STEW, LOBSTER, BAKED, CHOWDER, SAUSAGE, YELLOWTAIL),
    CHILI, DRINK_STAMINA,
}
P.PALADIN_RETRIBUTION = {
    label = "Retribution paladin",
    Flask(SUPREME),
    HOLY, SPELL_POWER, AGILITY, STRENGTH, ATTACK_POWER, HEALTH,
    Oil(SHADOW_OIL, BRILLIANT_WIZARD),
    CASTER_FOOD, CHILI,
    Cat("alcohol", "Alcohol", BLACK_LABEL, GREEN_GROG),
}

local function RangedHunter(label)
    return {
        label = label,
        Flask(AGGRESSION, WISDOM),
        AGILITY, ATTACK_POWER, MP5,
        Cat("hp", "HP", GREATER_FORTITUDE, PHALANX),
        Oil(MANA_OIL),
        Food(SWIFTSTRIKE, FLANK),
        CHILI,
    }
end
P.HUNTER_BEASTMASTERY = RangedHunter("Beast Mastery hunter")
P.HUNTER_MARKSMANSHIP = RangedHunter("Marksmanship hunter")
P.HUNTER_SURVIVAL = {
    label = "Survival hunter",
    Flask(AGGRESSION, PRECISION, WISDOM),
    AGILITY, STRENGTH, ATTACK_POWER, MP5,
    Cat("hp", "HP", GREATER_FORTITUDE, PHALANX),
    Weapon("mainhand", "Main-hand stone", 0, "temp", SHARPENING, WEIGHTSTONE),
    Weapon("offhand", "Off-hand stone", 1, "temp", SHARPENING, WEIGHTSTONE),
    Food(SWIFTSTRIKE, FLANK),
    CHILI,
}

local function PriestHealer(label)
    return {
        label = label,
        Flask(WISDOM, AGGRESSION),
        HEALING, MP5, CRIT_SPIRIT,
        Oil(MANA_OIL, LESSER_WIZARD),
        HEALER_FOOD, DRINK_SPIRIT,
    }
end
P.PRIEST_DISCIPLINE = PriestHealer("Discipline priest")
P.PRIEST_HOLY       = PriestHealer("Holy priest")
P.PRIEST_SHADOW = {
    label = "Shadow priest",
    Flask(SUPREME),
    SPELL_POWER, SHADOW, CRIT_INT, MP5,
    Cat("hp", "HP", GREATER_FORTITUDE, PHALANX),
    Oil(WIZARD_OIL),
    CASTER_FOOD,
}

P.SHAMAN_ELEMENTAL = {
    label = "Elemental shaman",
    Flask(SUPREME),
    SPELL_POWER, NATURE, FIRE, CRIT_ANY, MP5,
    Oil(WIZARD_OIL),
    Food(BAKED, LOBSTER),
}
P.SHAMAN_ENHANCEMENT = {
    label = "Enhancement shaman",
    Flask(SUPREME),
    AGILITY, STRENGTH, ATTACK_POWER, SPELL_POWER, NATURE, FIRE, SHADOW, HEALTH, MP5,
    -- An oil goes on beside the shaman's own weapon imbue.
    Weapon("mainhand", "Main-hand oil", 0, "temp", SHADOW_OIL),
    Weapon("offhand", "Off-hand oil", 1, "temp", SHADOW_OIL),
    Food(HACHEE),
    CHILI,
}
P.SHAMAN_RESTORATION = RestoHealer("Restoration shaman")

-- The scroll goes on beside the oil, and only on a staff.
local function Mage(label, fire, scroll)
    local imbue = Weapon("imbue", "Staff scroll", 0, "imbue", scroll)
    imbue.staffOnly = true
    local list = {
        label = label,
        Flask(SUPREME),
        SPELL_POWER, CRIT_ANY, MP5, HEALTH,
        Oil(WIZARD_OIL),
        imbue,
        CASTER_FOOD,
        SCROLL_ARMOR,
    }
    if fire then table.insert(list, 3, FIRE) end
    return list
end
P.MAGE_ARCANE = Mage("Arcane mage", true, IMBUE_PRECISION)
P.MAGE_FIRE   = Mage("Fire mage", true, IMBUE_FLAME)
P.MAGE_FROST  = Mage("Frost mage", false, IMBUE_PRECISION)

-- A Spellstone or Firestone takes the imbue slot, so it goes on beside the oil.
local function Warlock(label, fire, ...)
    local list = {
        label = label,
        Flask(SUPREME),
        SPELL_POWER, SHADOW, CRIT_INT,
        Oil(WIZARD_OIL),
        Weapon("imbue", "Spellstone / Firestone", 0, "imbue", ...),
        Food(BAKED, LOBSTER),
    }
    if fire then table.insert(list, 4, FIRE) end
    return list
end
P.WARLOCK_AFFLICTION  = Warlock("Affliction warlock", false, SPELLSTONE, GREATER_SPELLSTONE)
P.WARLOCK_DEMONOLOGY  = Warlock("Demonology warlock", true, SPELLSTONE, FIRESTONE, GREATER_SPELLSTONE)
P.WARLOCK_DESTRUCTION = Warlock("Destruction warlock", true, FIRESTONE)

--------------------------------------------------------------------------------
-- Which lists a class has. `tree` is the talent tree, left to right, and `name` its
-- English name; the first spec of a tree is the one chosen from the talents. Cat and
-- bear share a tree, so bear is picked by hand.
--
-- default   the list before any talent points are spent
-- legacy    (0.6 and older kept one list per class) the spec that list was for, so
--           changes made to it stay with it; none named = all of the class's lists.
--------------------------------------------------------------------------------

NC.SPECS = {
    WARRIOR = { default = "WARRIOR_FURY", legacy = "WARRIOR_FURY",
        { key = "WARRIOR_ARMS",       tree = 1, name = "Arms" },
        { key = "WARRIOR_FURY",       tree = 2, name = "Fury" },
        { key = "WARRIOR_PROTECTION", tree = 3, name = "Protection" } },
    PALADIN = { default = "PALADIN_RETRIBUTION",
        { key = "PALADIN_HOLY",        tree = 1, name = "Holy" },
        { key = "PALADIN_PROTECTION",  tree = 2, name = "Protection" },
        { key = "PALADIN_RETRIBUTION", tree = 3, name = "Retribution" } },
    HUNTER = { default = "HUNTER_BEASTMASTERY",
        { key = "HUNTER_BEASTMASTERY", tree = 1, name = "Beast Mastery" },
        { key = "HUNTER_MARKSMANSHIP", tree = 2, name = "Marksmanship" },
        { key = "HUNTER_SURVIVAL",     tree = 3, name = "Survival" } },
    ROGUE = { default = "ROGUE_COMBAT",
        { key = "ROGUE_ASSASSINATION", tree = 1, name = "Assassination" },
        { key = "ROGUE_COMBAT",        tree = 2, name = "Combat" },
        { key = "ROGUE_SUBTLETY",      tree = 3, name = "Subtlety" } },
    PRIEST = { default = "PRIEST_HOLY",
        { key = "PRIEST_DISCIPLINE", tree = 1, name = "Discipline" },
        { key = "PRIEST_HOLY",       tree = 2, name = "Holy" },
        { key = "PRIEST_SHADOW",     tree = 3, name = "Shadow" } },
    SHAMAN = { default = "SHAMAN_ENHANCEMENT",
        { key = "SHAMAN_ELEMENTAL",   tree = 1, name = "Elemental" },
        { key = "SHAMAN_ENHANCEMENT", tree = 2, name = "Enhancement" },
        { key = "SHAMAN_RESTORATION", tree = 3, name = "Restoration" } },
    MAGE = { default = "MAGE_FROST",
        { key = "MAGE_ARCANE", tree = 1, name = "Arcane" },
        { key = "MAGE_FIRE",   tree = 2, name = "Fire" },
        { key = "MAGE_FROST",  tree = 3, name = "Frost" } },
    WARLOCK = { default = "WARLOCK_AFFLICTION",
        { key = "WARLOCK_AFFLICTION",  tree = 1, name = "Affliction" },
        { key = "WARLOCK_DEMONOLOGY",  tree = 2, name = "Demonology" },
        { key = "WARLOCK_DESTRUCTION", tree = 3, name = "Destruction" } },
    DRUID = { default = "DRUID_CAT", legacy = "DRUID_CAT",
        { key = "DRUID_BALANCE",     tree = 1, name = "Balance" },
        { key = "DRUID_CAT",         tree = 2, name = "Feral", short = "Cat" },
        { key = "DRUID_BEAR",        tree = 2, name = "Feral", short = "Bear" },
        { key = "DRUID_RESTORATION", tree = 3, name = "Restoration" } },
}

end -- Forever lists

-- Every category of every list, for the bag scan's name lookup. Lists share
-- categories, so each is listed once.
NC.CATEGORIES = {}
local seen = {}
for _, profile in pairs(NC.PROFILES) do
    for _, cat in ipairs(profile) do
        if not seen[cat] then
            seen[cat] = true
            NC.CATEGORIES[#NC.CATEGORIES + 1] = cat
        end
    end
end
