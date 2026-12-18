local _, ns = ...
if type(ns) ~= "table" then
    ns = _G and _G.WowNote or {}
end

local QuickInsertBar = {}

-- Create the collapsible quick-insert toolbar for capturing live game entities.
function QuickInsertBar:Create(parent)
    local Theme = ns.Theme
    local L = ns.L or {}

    local bar = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    bar:SetHeight(30)
    Theme.ApplyBackdrop(bar, Theme.Colors.bgToolbar, Theme.Colors.border)

    -- Emit a status bar notification message.
    local function notify(msg, kind)
        if ns.EventBus then
            ns.EventBus:Emit("STATUS_NOTICE", msg, kind or "info")
        end
    end

    -- Display a combat Secret Value notice or fallback warning when entity capture fails.
    local function handleCaptureError(err, fallbackMsg)
        if err == "secret" then
            notify(L.STATUS_COMBAT_SECRET or "Restricted in combat", "warn")
        else
            notify(fallbackMsg, "warn")
        end
    end

    local buttons = {
        {
            text = L.QI_TARGET or "Target",
            width = 48,
            onClick = function()
                local ent, err = ns.ContextProvider:GetUnitEntity("target")
                if ent then
                    ns:InsertEntityIntoNote(ent, true)
                else
                    handleCaptureError(err, L.STATUS_NO_TARGET or "No target")
                end
            end,
        },
        {
            text = L.QI_MOUSEOVER or "Mouseover",
            width = 68,
            onClick = function()
                local ent, err = ns.ContextProvider:GetUnitEntity("mouseover")
                if ent then
                    ns:InsertEntityIntoNote(ent, true)
                else
                    handleCaptureError(err, L.STATUS_NO_MOUSEOVER or "No mouseover")
                end
            end,
        },
        {
            text = L.QI_AURAS or "Auras",
            width = 88,
            onClick = function(btn)
                local pAuras, pSec = ns.ContextProvider:GetUnitAuras("player")
                local tAuras, tSec = ns.ContextProvider:GetUnitAuras("target")
                local items = {}
                for i = 1, #pAuras do
                    local a = pAuras[i]
                    items[#items + 1] = {
                        label = "(自身) " .. (a.label or a.name),
                        onClick = function() ns:InsertEntityIntoNote(a, true) end,
                    }
                end
                for i = 1, #tAuras do
                    local a = tAuras[i]
                    items[#items + 1] = {
                        label = "(目标) " .. (a.label or a.name),
                        onClick = function() ns:InsertEntityIntoNote(a, true) end,
                    }
                end
                if #items == 0 and (pSec or tSec) then
                    notify(L.STATUS_COMBAT_SECRET or "Restricted in combat", "warn")
                    return
                end
                ns.Dialogs:ShowPopover(btn, L.QI_AURAS or "Auras", items, {
                    emptyText = L.STATUS_NO_AURAS or "No auras",
                })
            end,
        },
        {
            text = L.QI_QUESTS or "Quests",
            width = 64,
            onClick = function(btn)
                local quests = ns.ContextProvider:GetActiveQuests()
                local items = {}
                for i = 1, #quests do
                    local q = quests[i]
                    items[#items + 1] = {
                        label = q.label or q.name,
                        onClick = function() ns:InsertEntityIntoNote(q, true) end,
                    }
                end
                ns.Dialogs:ShowPopover(btn, L.QI_QUESTS or "Quests", items, {
                    emptyText = L.STATUS_NO_QUESTS or "No quests",
                })
            end,
        },
        {
            text = L.QI_PARTY or "Party",
            width = 68,
            onClick = function(btn)
                local members, sec = ns.ContextProvider:GetPartyMembers()
                if #members == 0 and sec then
                    notify(L.STATUS_COMBAT_SECRET or "Restricted in combat", "warn")
                    return
                end
                local items = {}
                for i = 1, #members do
                    local m = members[i]
                    items[#items + 1] = {
                        label = m.name,
                        onClick = function() ns:InsertEntityIntoNote(m, true) end,
                    }
                end
                local opts = {
                    emptyText = L.STATUS_NO_PARTY or "Not in group",
                }
                if #members > 0 then
                    opts.headerAction = {
                        text = L.QI_INSERT_ALL_PARTY or "Insert Whole Group",
                        onClick = function()
                            local parts = {}
                            for i = 1, #members do
                                parts[#parts + 1] = ns.ContextProvider:FormatEntity(members[i])
                            end
                            ns:InsertRawTextIntoNote(table.concat(parts, ", "), true)
                        end,
                    }
                end
                ns.Dialogs:ShowPopover(btn, L.QI_PARTY or "Party/Raid", items, opts)
            end,
        },
        {
            text = L.QI_LOCATION or "Location",
            width = 64,
            onClick = function()
                local loc, err = ns.ContextProvider:GetCurrentLocation()
                if loc then
                    ns:InsertEntityIntoNote(loc, true)
                else
                    handleCaptureError(err, L.STATUS_NO_LOCATION or "No location")
                end
            end,
        },
        {
            text = L.QI_WAYPOINT or "Waypoint",
            width = 64,
            onClick = function()
                local wp, err = ns.MapCapture:GetUserWaypoint()
                if wp then
                    ns:InsertEntityIntoNote(wp, true)
                else
                    handleCaptureError(err, L.STATUS_NO_WAYPOINT or "No waypoint")
                end
            end,
        },
        {
            text = L.QI_RECENT or "Recent",
            width = 64,
            onClick = function(btn)
                local recent = ns.TooltipCapture and ns.TooltipCapture:GetRecentEntities() or {}
                local items = {}
                for i = 1, #recent do
                    local r = recent[i]
                    items[#items + 1] = {
                        label = string.format("[%s] %s", r.kindLabel or r.kind or "", r.name or ""),
                        onClick = function() ns:InsertEntityIntoNote(r, true) end,
                    }
                end
                ns.Dialogs:ShowPopover(btn, L.QI_RECENT or "Recent Entities", items, {
                    emptyText = L.STATUS_NO_RECENT or "Empty",
                })
            end,
        },
    }

    local x = 6
    for i = 1, #buttons do
        local def = buttons[i]
        local b = Theme.CreateFlatButton(bar, def.text, def.width, 22)
        b:SetPoint("LEFT", x, 0)
        b:SetScript("OnClick", function(selfBtn)
            ns.SafeCall("QuickInsert:" .. def.text, def.onClick, selfBtn)
        end)
        x = x + def.width + 4
    end

    return bar
end

ns.QuickInsertBar = QuickInsertBar
return QuickInsertBar
