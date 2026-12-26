--------------------------------------------------------------------------------
-- nugsConsumes
-- Copyright (c) 2026 nugs. All Rights Reserved.
-- Unauthorized copying, distribution, or modification is prohibited. See LICENSE.
--------------------------------------------------------------------------------
-- nugsConsumes  -  Editor.lua
-- The Consumables page of the window: the list editor. On Forever, the class's specs
-- along the top - the one picked there is also the one the row uses, and Auto follows
-- the talents. This list's categories on the left, each with a switch for its
-- tracking; the chosen category's items on the right. Add an item by name, by
-- shift-clicking it from the bags, or by a buff's spell ID; take any item or category
-- out; make new categories; reset the list to the shipped one. Opened with /ncons edit.
--
-- An ordinary (insecure) window, so it works in combat; the row itself is rebuilt
-- when combat ends (NC.Rebuild waits). The data side is Edits.lua.
--------------------------------------------------------------------------------

local _, NC = ...
local Kit = NC.Kit

local GOOD = { 0.35, 0.90, 0.45 }

local LEFT_W  = 244     -- the categories, scroll bar included
local RIGHT_X = 272
local BAR     = 12      -- room for a scroll bar
local CAT_H, ITEM_H = 34, 32
local FOOT_H  = 46      -- the status line and Reset

local window
local pane              -- the two lists; its parts hang off it
local selected          -- the category key shown on the right

-- The list being edited is the one the row uses.
local function List() return NC.ListKey() end

local function Status(msg, good)
    pane.status:SetText(msg or "")
    pane.status:SetTextColor(unpack(good and GOOD or Kit.C.danger))
end

-- After a change: say so, say when it waits for the end of combat, and redraw.
local function Done(msg)
    Status(InCombatLockdown() and msg .. " Applies when combat ends." or msg, true)
    window:Refresh()
end

local function EntryDetail(entry)
    if entry.aura and not entry.item then return ("Buff spell %d"):format(entry.aura) end
    local id = entry.item or NC.db.itemIDs[entry.name]
    return id and ("Item %d"):format(id) or "Found by name in your bags"
end

local function CategoryIcon(cat)
    local spell = cat.raidBuff and cat.raidBuff.cast or cat.spellBuff and cat.spellBuff.spells[1]
    return NC.Icon(spell and { aura = spell } or cat.items[1] or {})
end

-- What to say in place of items, for a category that has none.
local function EmptyText(cat)
    if cat.raidBuff then
        local class = cat.raidBuff.class
        local name = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]) or class
        return ("A class buff. It shows when a %s is in your group and you lack it, "
            .. "or, on a %s, while anyone lacks it. Then a click casts it."):format(name, name)
    elseif cat.spellBuff then
        return "A poison you cast on yourself. It shows while none is up (two with "
            .. "Dragon-Tempered Blades) or one is running out. Then a click casts the best one you know."
    end
    return "Add the first one below."
end

--------------------------------------------------------------------------------
-- Changes
--------------------------------------------------------------------------------
local function AddFromBox()
    if not selected then return end
    local entry, err = NC.ParseEntry(pane.addBox:GetText())
    if not entry then Status(err); return end
    local ok, why = NC.AddItem(List(), selected, entry)
    if not ok then Status(why); return end
    pane.addBox:SetText("")
    pane.addBox:ClearFocus()
    Done("Added " .. entry.name .. ".")
end

local function NewCategory()
    local key, err = NC.AddCategory(List(), pane.newCatBox:GetText())
    if not key then Status(err); return end
    selected = key
    pane.newCatBox:SetText("")
    pane.newCatBox:ClearFocus()
    Done("Category made. Now add its items on the right.")
    pane.cats:Go(math.huge)   -- it is at the end
end

local function SetTracked(cat, on)
    NC.SetTracked(List(), cat.key, on)
    Done(on and (cat.label .. " is tracked again.") or (cat.label .. " is switched off."))
end

--------------------------------------------------------------------------------
-- The two lists. Rows are made as they are needed and reused.
--------------------------------------------------------------------------------
local function CategoryRow(i)
    local row = Kit.ListRow(pane.cats.content, { toggle = true, height = CAT_H - 2, iconSize = 20 })
    row:SetPoint("TOPLEFT", 0, -(i - 1) * CAT_H)
    row:SetPoint("TOPRIGHT", 0, -(i - 1) * CAT_H)
    row.onClick = function(self)
        selected = self.cat.key
        Status("")
        pane.items:Go(0, true)
        window:Refresh()
    end
    row.onToggle = function(self, on) SetTracked(self.cat, on) end
    row.toggle:HookScript("OnEnter", function(self)
        Kit.ShowTip(self, self.isOn and "Tracked" or "Switched off", self.isOn
            and "Click to stop tracking it: no button on the row. Its items are kept."
            or "Click to track it again.")
    end)
    row.toggle:HookScript("OnLeave", function() GameTooltip:Hide() end)
    pane.catRows[i] = row
    return row
end

local function ItemRow(i)
    local row = CreateFrame("Frame", nil, pane.items.content)
    row:SetHeight(ITEM_H)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * ITEM_H)
    row:SetPoint("TOPRIGHT", 0, -(i - 1) * ITEM_H)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(22, 22)
    row.icon:SetPoint("LEFT", 0, 0)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.remove = Kit.Button(row, "", 24, 24, function()
        local name = row.entry.name
        NC.RemoveItem(List(), selected, name)
        Done("Removed " .. name .. ".")
    end, "ghost")
    row.remove:SetIcon("close", 10)
    row.remove:SetPoint("RIGHT", 0, 0)
    row.remove.tip = "Take it out of this category"
    row.detail = Kit.Text(row, "", 10.5, Kit.C.sub)
    row.detail:SetPoint("RIGHT", row.remove, "LEFT", -6, 0)
    row.name = Kit.Text(row, "", 12)
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 10, 0)
    row.name:SetPoint("RIGHT", row.detail, "LEFT", -10, 0)
    row.name:SetWordWrap(false)
    pane.itemRows[i] = row
    return row
end

local function Refresh()
    local list = List()
    -- Another list now: its categories are not the old one's.
    if pane.listKey ~= list then
        pane.listKey, selected = list, nil
        pane.items:Go(0, true)
    end

    -- Keep the selection if it still exists, else the first category.
    local cats, current = NC.EditableCategories(list), nil
    for _, cat in ipairs(cats) do if cat.key == selected then current = cat end end
    current = current or cats[1]
    selected = current and current.key

    for i, cat in ipairs(cats) do
        local row, on = pane.catRows[i] or CategoryRow(i), NC.IsTracked(list, cat.key)
        row.cat = cat
        row:Set({ title = cat.label, icon = CategoryIcon(cat), selected = cat == current, dim = not on, on = on })
        row:Show()
    end
    for i = #cats + 1, #pane.catRows do pane.catRows[i]:Hide() end
    pane.cats.content:SetHeight(math.max(1, #cats * CAT_H))
    pane.cats:UpdateBar()

    local cast = current and (current.raidBuff or current.spellBuff)
    pane.catLabel:SetText(current and current.label or "No categories")
    pane.catNote:SetText(not current and "Make one on the left."
        or not NC.IsTracked(list, current.key) and "Switched off: no button on the row. Its items are kept."
        or cast and "Cast, not carried."
        or #current.items > 0 and "A click uses the first one you carry."
        or "No items yet, so no button on the row.")
    pane.removeCat:SetShown(current ~= nil)

    -- A buff you cast has nothing to list or add.
    local items = current and not cast and current.items or {}
    for i, entry in ipairs(items) do
        local row = pane.itemRows[i] or ItemRow(i)
        row.entry = entry
        row.icon:SetTexture(NC.Icon(entry))
        row.name:SetText(entry.name)
        row.detail:SetText(EntryDetail(entry))
        row:Show()
    end
    for i = #items + 1, #pane.itemRows do pane.itemRows[i]:Hide() end
    pane.items.content:SetHeight(math.max(1, #items * ITEM_H))
    pane.items:UpdateBar()
    pane.empty:SetShown(current ~= nil and #items == 0)
    if current then pane.empty:SetText(EmptyText(current)) end
    pane.addBox:SetShown(current ~= nil and not cast)
    pane.addButton:SetShown(current ~= nil and not cast)
end

--------------------------------------------------------------------------------
-- The page
--------------------------------------------------------------------------------

-- "Fury warrior list, from your talents. Tracking 9 of 11."
local function Subtitle()
    local key, how = NC.ListKey()
    local tracked, total = NC.TrackedCount(key)
    local count = total > 0 and ("Tracking %d of %d."):format(tracked, total) or "Nothing in it yet."
    local why = { picked = "picked by you", talents = "from your talents", default = "no talents yet" }
    if not why[how] then return "What to keep up. " .. count end
    return ("%s list, %s. %s"):format(NC.ListLabel(key), why[how], count)
end

-- Auto, then the class's lists. Nothing on retail: one list.
local function SpecCard(page, specs)
    local options = { { key = "auto", label = "Auto", tip = "Follows your talents: the tree with the most points." } }
    for _, spec in ipairs(specs) do
        options[#options + 1] = { key = spec.key, label = spec.short or spec.name,
            tip = "Always this list on this character, whatever the talents. With dual spec, each keeps its own." }
    end
    page:Card():Segment({
        label = "List to use", options = options,
        get = function() return NC.PickedList() or "auto" end,
        set = function(key)
            NC.PickList(key ~= "auto" and key or nil)
            Done(key == "auto" and ("Following your talents: %s."):format(NC.ListLabel(List()))
                 or ("Using the %s list."):format(NC.ListLabel(key)))
        end,
    })
end

-- `height` is what the page has room for, so that only the two lists ever scroll.
local function BuildPane(width, height)
    pane = CreateFrame("Frame", "nugsConsumesEditor")
    pane.catRows, pane.itemRows = {}, {}
    local rightW = width - RIGHT_X

    local divider = pane:CreateTexture(nil, "ARTWORK")
    divider:SetPoint("TOPLEFT", LEFT_W + 11, 0)
    divider:SetPoint("BOTTOMLEFT", LEFT_W + 11, FOOT_H)
    divider:SetWidth(1)
    divider:SetColorTexture(unpack(Kit.C.line))
    local rule = pane:CreateTexture(nil, "ARTWORK")
    rule:SetPoint("BOTTOMLEFT", 0, FOOT_H - 8)
    rule:SetPoint("BOTTOMRIGHT", 0, FOOT_H - 8)
    rule:SetHeight(1)
    rule:SetColorTexture(unpack(Kit.C.line))

    local function ScrollList(x, w, top)
        local scroll = Kit.Scroll(pane, w - BAR)
        scroll:SetPoint("TOPLEFT", x, -top)
        scroll:SetSize(w - BAR, height - top - FOOT_H - 42)
        Kit.Fade(scroll, Kit.C.card)
        return scroll
    end
    -- A box with a button that does the same as Enter. Not the box's own `set`, which
    -- also runs on clicking away: half a name must not become an item.
    local function Adder(x, w, field, button, kind, func)
        local box = Kit.Field(pane, field)
        box:SetPoint("BOTTOMLEFT", x, FOOT_H + 2)
        box:SetWidth(w - 62)
        box:SetScript("OnEnterPressed", func)
        local b = Kit.Button(pane, button, 54, 28, func, kind)
        b:SetPoint("LEFT", box, "RIGHT", 8, 0)
        return box, b
    end

    -- Left: the categories, each with its tracking switch.
    pane.cats = ScrollList(0, LEFT_W, 0)
    pane.newCatBox, pane.newCatButton = Adder(0, LEFT_W, { placeholder = "New category" }, "Create", nil, NewCategory)

    -- Right: the chosen category's items.
    pane.removeCat = Kit.Button(pane, "Remove category", 142, 28, function()
        NC.RemoveCategory(List(), selected)
        selected = nil
        Done("Category removed.")
    end, "danger")
    pane.removeCat:SetIcon("trash", 12)
    pane.removeCat:SetPoint("TOPRIGHT", 0, -2)
    pane.catLabel = Kit.Text(pane, "", 15)
    pane.catLabel:SetPoint("TOPLEFT", RIGHT_X, -1)
    pane.catLabel:SetPoint("RIGHT", pane.removeCat, "LEFT", -10, 0)
    pane.catLabel:SetWordWrap(false)
    pane.catNote = Kit.Text(pane, "", 11, Kit.C.sub)
    pane.catNote:SetPoint("TOPLEFT", RIGHT_X, -22)
    pane.items = ScrollList(RIGHT_X, rightW, 48)
    pane.empty = Kit.Text(pane, "", 12, Kit.C.sub)
    pane.empty:SetPoint("TOPLEFT", RIGHT_X, -52)
    pane.empty:SetWidth(rightW - BAR)
    pane.empty:SetSpacing(3)
    pane.addBox, pane.addButton = Adder(RIGHT_X, rightW, {
        label = "Add an item", placeholder = "Type an item, or shift-click it in your bags",
        tip = { "Its name exactly as in game, or click here and shift-click it in your bags.",
                "A buff's spell ID works too." },
    }, "Add", "primary", AddFromBox)

    pane.status = Kit.Text(pane, "", 11.5)
    pane.status:SetPoint("BOTTOMLEFT", 1, 8)
    local reset = Kit.Button(pane, "Reset to defaults", 126, 28, function()
        StaticPopup_Show("NUGSCONSUMES_RESET")
    end, "danger")
    reset:SetPoint("BOTTOMRIGHT", 0, 0)
    pane.status:SetPoint("RIGHT", reset, "LEFT", -12, 0)
    pane.status:SetWordWrap(false)
    pane.Refresh = Refresh
end

function NC.BuildEditorPage(win)
    window = win
    local page = win:Page({ key = "list", label = "Consumables", icon = "drop", subtitle = Subtitle })
    local specs = NC.Specs()
    if specs then SpecCard(page, specs) end
    local height = specs and 412 or 478
    BuildPane(page.width - 32, height)
    page:Card():Custom(pane, height)
    win:HookScript("OnHide", function() Status("") end)
end

StaticPopupDialogs["NUGSCONSUMES_RESET"] = {
    text = "Put this consumables list back to the default? Your additions, removals and on/off switches for it are lost.",
    button1 = YES or "Yes",
    button2 = NO or "No",
    OnAccept = function()
        NC.ResetClass(List())
        selected = nil
        Done("Back to the default list.")
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

-- Shift-clicking an item puts its link in the add box while that box has focus,
-- the way it would go into the chat box. A post-hook: chat itself is untouched.
local function OnInsertLink(text)
    if pane and window:IsShown() and pane.addBox:HasFocus() and type(text) == "string" then
        pane.addBox:SetText(text)
        -- The bags also take a shift-click as "split this stack".
        C_Timer.After(0, function()
            if StackSplitFrame and StackSplitFrame:IsShown() then StackSplitFrame:Hide() end
        end)
    end
end
if ChatFrameUtil and ChatFrameUtil.InsertLink then
    hooksecurefunc(ChatFrameUtil, "InsertLink", OnInsertLink)
elseif ChatEdit_InsertLink then
    hooksecurefunc("ChatEdit_InsertLink", OnInsertLink)
end
