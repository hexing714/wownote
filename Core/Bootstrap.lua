local _, ns = ...
if type(ns) ~= "table" then
    ns = _G and _G.WowNote or {}
end

--------------------------------------------------------------------------------
-- Public Entrypoints (used by Bindings.xml, Slash Commands, and Capture Modules)
--------------------------------------------------------------------------------
-- Toggle visibility of the main wownote window.
function ns:ToggleMainFrame()
    ns.SafeCall("WowNote:ToggleMainFrame", function()
        if ns.MainFrame then
            ns.MainFrame:Toggle()
        end
    end)
end

-- Create a new note page, select it, and open the main window.
function ns:CreateNewPageAndOpen(title)
    ns.SafeCall("WowNote:CreateNewPageAndOpen", function()
        local page = ns.NoteManager:CreatePage({ title = title })
        ns.NoteManager:SetActivePage(page.id)
        if ns.MainFrame then
            ns.MainFrame:Create():Show()
            ns.MainFrame:LoadActivePage()
        end
    end)
end

-- Open the diagnostics and bug report dialog on the specified tab.
function ns:OpenDiagWindow(tab)
    ns.SafeCall("WowNote:OpenDiagWindow", function()
        if ns.Dialogs then
            ns.Dialogs:ShowDiagWindow(tab or "dump")
        end
    end)
end

-- Insert raw text at the active editor cursor or append it directly to the active page.
function ns:InsertRawTextIntoNote(text, showNotice)
    if not text or text == "" then
        return false
    end
    local L = ns.L or {}
    local page = ns.NoteManager and ns.NoteManager:GetActivePage()
    if not page then
        return false
    end
    if page.locked then
        if ns.EventBus then
            ns.EventBus:Emit("STATUS_NOTICE", L.STATUS_READONLY or "Locked", "warn")
        end
        return false
    end

    -- If main frame is visible and an edit box is available, insert at cursor
    if ns.MainFrame and ns.MainFrame.frame and ns.MainFrame.frame:IsShown() and ns.LinkHook then
        local ok = ns.LinkHook:InsertTextAtCursor(text .. " ", true)
        if ok then
            if showNotice and ns.EventBus then
                ns.EventBus:Emit("STATUS_NOTICE", string.format(L.STATUS_CAPTURED or "Inserted: %s", text), "success")
            end
            return true
        end
    end

    -- Fallback: append directly to active page (even if window is closed, e.g. via hover hotkey or map click)
    if page.mode == "checklist" then
        local _, err = ns.NoteManager:AddChecklistItem(page.id, text, false)
        if err == "limit_reached" then
            ns.Print(string.format(L.STATUS_ITEM_LIMIT or "Limit %d", ns.MAX_CHECKLIST_ITEMS or 200))
            return false
        end
    else
        local cur = page.text or ""
        local sep = (cur ~= "" and cur:sub(-1) ~= "\n") and "\n" or ""
        ns.NoteManager:UpdateText(page.id, cur .. sep .. text, true)
    end

    if showNotice then
        local msg = string.format(L.STATUS_CAPTURED or "Inserted: %s", text)
        if ns.MainFrame and ns.MainFrame.frame and ns.MainFrame.frame:IsShown() then
            ns.EventBus:Emit("STATUS_NOTICE", msg, "success")
        else
            ns.Print(msg)
        end
    end
    return true
end

-- Record a captured entity into recent history, format it, and insert it into the active note.
function ns:InsertEntityIntoNote(entity, showNotice)
    if not entity then
        return false
    end
    if ns.TooltipCapture then
        ns.TooltipCapture:RecordEntity(entity)
    end
    local formatted = ns.ContextProvider and ns.ContextProvider:FormatEntity(entity) or tostring(entity.name or "")
    return self:InsertRawTextIntoNote(formatted, showNotice)
end

-- Capture the most recently hovered tooltip entity (or mouseover unit) and insert it into the note.
function ns:CaptureHoveredTooltip()
    ns.SafeCall("WowNote:CaptureHoveredTooltip", function()
        local L = ns.L or {}
        local entity = ns.TooltipCapture and ns.TooltipCapture:GetLastHovered()
        if not entity then
            -- Try live mouseover unit as fallback
            if ns.ContextProvider then
                entity = ns.ContextProvider:GetUnitEntity("mouseover")
            end
        end
        if not entity then
            local msg = L.STATUS_NO_HOVER or "No hovered entity"
            if ns.MainFrame and ns.MainFrame.frame and ns.MainFrame.frame:IsShown() then
                ns.EventBus:Emit("STATUS_NOTICE", msg, "warn")
            else
                ns.Print(msg)
            end
            return
        end
        self:InsertEntityIntoNote(entity, true)
    end)
end

-- Build a single-line summary of addon memory usage, undo snapshots, and frame pool stats.
function ns.GetMemorySummary()
    local memStr = "n/a"
    if _G and type(_G.UpdateAddOnMemoryUsage) == "function" and type(_G.GetAddOnMemoryUsage) == "function" then
        pcall(_G.UpdateAddOnMemoryUsage)
        local ok, kb = pcall(_G.GetAddOnMemoryUsage, ns.ADDON_NAME)
        if ok and type(kb) == "number" then
            memStr = string.format("%.1f KB", kb)
        end
    elseif collectgarbage then
        local ok, kb = pcall(collectgarbage, "count")
        if ok and type(kb) == "number" then
            memStr = string.format("%.1f KB (Lua VM)", kb)
        end
    end

    local poolParts = {}
    if ns.MainFrame and ns.MainFrame.frame then
        local f = ns.MainFrame.frame
        if f.sidebar and f.sidebar._pool then
            local a, i, t = f.sidebar._pool:GetStats()
            poolParts[#poolParts + 1] = string.format("SidebarPool(%d/%d/%d)", a, i, t)
        end
        if f.checklistEditor and f.checklistEditor._pool then
            local a, i, t = f.checklistEditor._pool:GetStats()
            poolParts[#poolParts + 1] = string.format("ChecklistPool(%d/%d/%d)", a, i, t)
        end
    end

    local undoCount = 0
    if ns.NoteManager and ns.NoteManager._undoStacks then
        for _, st in pairs(ns.NoteManager._undoStacks) do
            undoCount = undoCount + #st
        end
    end

    local poolsText = (#poolParts > 0) and table.concat(poolParts, ", ") or "UI lazy-unloaded"
    return string.format("%s | UndoSnapshots=%d | %s", memStr, undoCount, poolsText)
end

--------------------------------------------------------------------------------
-- Slash Commands (/wn, /wownote)
--------------------------------------------------------------------------------
-- Parse and dispatch /wn and /wownote slash commands.
function ns:HandleSlashCommand(rawMsg)
    ns.SafeCall("SlashCommand", function()
        local L = ns.L or {}
        local msg = ns.Trim(rawMsg or "")
        local cmd, rest = msg:match("^(%S+)%s*(.-)$")
        cmd = cmd and cmd:lower() or ""

        if cmd == "" then
            self:ToggleMainFrame()
        elseif cmd == "new" then
            self:CreateNewPageAndOpen(rest ~= "" and rest or nil)
        elseif cmd == "diag" then
            self:OpenDiagWindow("logs")
        elseif cmd == "dump" then
            self:OpenDiagWindow("dump")
        elseif cmd == "debug" then
            local arg = (rest or ""):lower()
            local enable
            if arg == "on" or arg == "1" or arg == "true" then
                enable = true
            elseif arg == "off" or arg == "0" or arg == "false" then
                enable = false
            else
                enable = not ns.Logger:IsDebugMode()
            end
            ns.Logger:SetDebugMode(enable)
            ns.Print(enable and (L.DEBUG_ENABLED or "Debug ON") or (L.DEBUG_DISABLED or "Debug OFF"))
        elseif cmd == "test" then
            local res = ns.SelfTest:Run()
            ns.Print(res.report)
            ns.Print("Tip: run /wn dump to copy the full report.")
        elseif cmd == "resetpos" then
            if ns.MainFrame then
                ns.MainFrame:Create()
                ns.MainFrame:ResetPosition()
            end
            ns.Print(L.POS_RESET or "Window position reset.")
        elseif cmd == "mem" then
            ns.Print("Memory: " .. ns.GetMemorySummary())
        elseif cmd == "export" then
            local scope = (rest == "all") and "all" or "page"
            if ns.Dialogs then
                ns.Dialogs:ShowExportTxtDialog(scope)
            end
        elseif cmd == "share" then
            if ns.Dialogs then
                ns.Dialogs:ShowShareDialog("export")
            end
        elseif cmd == "import" then
            if ns.Dialogs then
                ns.Dialogs:ShowShareDialog("import")
            end
        else
            ns.Print(L.HELP_HEADER or "wownote commands:")
            ns.Print("  " .. (L.HELP_TOGGLE or "/wn"))
            ns.Print("  " .. (L.HELP_NEW or "/wn new [title]"))
            ns.Print("  " .. (L.HELP_DIAG or "/wn diag"))
            ns.Print("  " .. (L.HELP_DUMP or "/wn dump"))
            ns.Print("  " .. (L.HELP_DEBUG or "/wn debug [on|off]"))
            ns.Print("  " .. (L.HELP_TEST or "/wn test"))
            ns.Print("  " .. (L.HELP_RESETPOS or "/wn resetpos"))
        end
    end)
end

--------------------------------------------------------------------------------
-- Addon Lifecycle Events
--------------------------------------------------------------------------------
if _G and type(_G.CreateFrame) == "function" then
    local loader = CreateFrame("Frame")
    loader:RegisterEvent("ADDON_LOADED")
    loader:RegisterEvent("PLAYER_LOGIN")
    loader:RegisterEvent("PLAYER_LOGOUT")

    loader:SetScript("OnEvent", function(_, event, arg1)
        if event == "ADDON_LOADED" and arg1 == ns.ADDON_NAME then
            ns.SafeCall("Bootstrap:ADDON_LOADED", function()
                ns.Storage:Init()
                ns.NoteManager:Init(ns.Storage)
                ns.TooltipCapture:Init()
                ns.LinkHook:Init()
                if ns.ShareTransport then
                    ns.ShareTransport:Init()
                end

                _G.SLASH_WOWNOTE1 = "/wn"
                _G.SLASH_WOWNOTE2 = "/wownote"
                _G.SlashCmdList["WOWNOTE"] = function(msg)
                    ns:HandleSlashCommand(msg)
                end

                ns.Logger:Info("Bootstrap", "wownote v" .. ns.VERSION .. " loaded")
            end)
        elseif event == "PLAYER_LOGIN" then
            ns.SafeCall("Bootstrap:PLAYER_LOGIN", function()
                ns.MapCapture:Init()
                ns.MinimapButton:Init()
                ns.Logger:Info("Bootstrap", "PLAYER_LOGIN complete")
            end)
        elseif event == "PLAYER_LOGOUT" then
            ns.SafeCall("Bootstrap:PLAYER_LOGOUT", function()
                if ns.Logger then
                    ns.Logger:PersistToDB()
                end
            end)
        end
    end)
end
