--------------------------------------------------------------------------------
-- nugsConsumes
-- Copyright (c) 2026 nugs. All Rights Reserved.
-- Unauthorized copying, distribution, or modification is prohibited. See LICENSE.
--------------------------------------------------------------------------------
-- nugsConsumes  -  Options.lua
-- The one window, with two pages: When to show (where the row shows, when it hides,
-- whether it is locked) and Consumables (the list editor, Editor.lua). /ncons opens
-- the first, /ncons edit the second.
--
-- It is an ordinary frame, not a secure one, so it opens and saves in combat too;
-- the row's visibility is a protected change and is applied on leaving combat
-- (Core.lua's PLAYER_REGEN_ENABLED handler already calls ApplyVisibility).
--
-- This file says WHAT the settings are. How a row or a switch looks and works is
-- nugsUI.lua's business, shared with the rest of the nugs addons.
--------------------------------------------------------------------------------

local _, NC = ...
local Kit = NC.Kit

-- The family's own colours, for what is drawn by hand: the row's title bar (Core.lua).
NC.C = {
    accent = { 0.35, 0.72, 1.00, 1.00 },
    text   = { 0.82, 0.82, 0.82 },
    faint  = { 0.50, 0.50, 0.50 },
    gold   = { 1.00, 0.84, 0.42 },
}

local window

--------------------------------------------------------------------------------
-- When to show
--------------------------------------------------------------------------------
local function ShowIn(key, row)
    row.get = function() return NC.db.show[key] == true end
    row.set = function(on) NC.SetShowWhen(key, on) end
    row.default = function() return NC.defaults.show[key] == true end
    if key ~= "always" then row.grey = function() return NC.db.show.always end end
    return row
end

local function BuildShowPage()
    local page = window:Page({
        key = "show", label = "When to show", icon = "eye",
        subtitle = "Where you see the row of buttons. In combat it is always hidden.",
    })

    local card = page:Card("Show the row")
    card:Switch(ShowIn("always", { label = "Always", desc = "Everywhere. When off, only in the places below." }))
    card:Switch(ShowIn("party", { label = "In dungeons" }))
    card:Switch(ShowIn("raid", { label = "In raids" }))
    card:Switch(ShowIn("pvp", { label = "In battlegrounds and arenas" }))
    card:Note("|cfff56b66Everything is switched off, so the row never shows.|r", function()
        local show = NC.db.show
        return not (show.always or show.party or show.raid or show.pvp)
    end)

    card = page:Card("Out of the way")
    for _, opt in ipairs(NC.HIDE_OPTIONS) do
        card:Switch({
            label = opt.label, desc = opt.tip,
            get = function() return NC.db.hideWhen[opt.key] == true end,
            set = function(on) NC.SetHideWhen(opt.key, on) end,
            default = function() return NC.HIDE_DEFAULTS[opt.key] end,
        })
    end

    card = page:Card("Placing")
    card:Switch({
        label = "Lock the row",
        desc = "Hides its title too, so only the buttons are left. Unlocked, drag the title to move it.",
        get = function() return NC.db.locked == true end,
        set = function(on) NC.SetLocked(on, true) end,
        default = function() return false end,
    })
end

--------------------------------------------------------------------------------
-- The window
--------------------------------------------------------------------------------
local function BuildWindow()
    window = Kit.Window({
        name = "nugsConsumesOptions", title = "nugsConsumes", version = NC.version,
        icon = NC.ICON, width = 900, height = 600,
    })
    BuildShowPage()
    NC.BuildEditorPage(window)
    window:Signature("/ncons help")
    window:FootButton(function() return NC.db.locked and "Unlock the row" or "Lock the row" end,
        function() return NC.db.locked and "lock" or "unlock" end,
        function() NC.SetLocked(not NC.db.locked, true) end)
end

function NC.RefreshOptions()
    if window then window:Refresh() end
end

-- Opens the window on a page. Asked again for the page already in view, it closes.
local function Toggle(key)
    if not window then BuildWindow() end
    if window:IsShown() and window.at == key then
        window:Hide()
        return
    end
    window:Open(key)
    window:Show()
    window:Raise()
end

-- For nugsSuite: always ends up open, never closed.
function NC.OpenOptions()
    if not (window and window:IsShown()) then Toggle(window and window.at or "show") end
end

-- /ncons closes the window whichever page it is on.
function NC.ToggleOptions() Toggle(window and window:IsShown() and window.at or "show") end
function NC.ToggleEditor() Toggle("list") end
