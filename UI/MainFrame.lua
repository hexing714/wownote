local _, ns = ...
if type(ns) ~= "table" then
    ns = _G and _G.WowNote or {}
end

local MainFrame = {
    frame = nil,
}

-- Lazily create and configure the main resizable, movable wownote window and its sub-panels.
function MainFrame:Create()
    if self.frame then
        return self.frame
    end

    local Theme = ns.Theme
    local L = ns.L or {}
    local winState = ns.Storage:GetWindowState()

    local f = CreateFrame("Frame", "WowNoteMainFrame", UIParent, "BackdropTemplate")
    f:SetSize(winState.width or 760, winState.height or 500)
    f:SetPoint(winState.point or "CENTER", UIParent, winState.relPoint or "CENTER", winState.x or 0, winState.y or 0)
    f:SetFrameStrata("MEDIUM")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetResizable(true)
    f:SetScript("OnMouseDown", function(selfFrame)
        if selfFrame.Raise then
            selfFrame:Raise()
        end
    end)
    if f.SetResizeBounds then
        f:SetResizeBounds(660, 380, 1280, 900)
    elseif f.SetMinResize then
        f:SetMinResize(660, 380)
    end
    Theme.ApplyBackdrop(f, Theme.Colors.bgMain, Theme.Colors.border)

    -- Esc closes the main frame cleanly
    if _G.UISpecialFrames then
        table.insert(_G.UISpecialFrames, "WowNoteMainFrame")
    end

    -- Top Drag Title Bar
    local titleBar = CreateFrame("Frame", nil, f, "BackdropTemplate")
    titleBar:SetHeight(30)
    titleBar:SetPoint("TOPLEFT", 0, 0)
    titleBar:SetPoint("TOPRIGHT", 0, 0)
    Theme.ApplyBackdrop(titleBar, Theme.Colors.bgToolbar, Theme.Colors.border)
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart", function() f:StartMoving() end)
    titleBar:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        self:PersistWindowState()
    end)

    local brand = titleBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    brand:SetPoint("LEFT", 10, 0)
    brand:SetTextColor(Theme.Colors.accent[1], Theme.Colors.accent[2], Theme.Colors.accent[3], 1)
    brand:SetText(L.ADDON_TITLE or "wownote")

    local closeBtn = Theme.CreateFlatButton(titleBar, "X", 24, 22)
    closeBtn:SetPoint("RIGHT", -4, 0)
    closeBtn:SetScript("OnClick", function() f:Hide() end)

    local settingsBtn = Theme.CreateFlatButton(titleBar, L.SETTINGS_BTN or "Settings", 52, 22)
    settingsBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
    settingsBtn:SetScript("OnClick", function() ns.Dialogs:ShowSettingsDialog() end)

    local diagBtn = Theme.CreateFlatButton(titleBar, L.DEBUG_BTN or "Debug", 48, 22)
    diagBtn:SetPoint("RIGHT", settingsBtn, "LEFT", -4, 0)
    diagBtn:SetScript("OnClick", function() ns.Dialogs:ShowDiagWindow("dump") end)
    f.diagBtn = diagBtn

    local importBtn = Theme.CreateFlatButton(titleBar, L.IMPORT_BTN or "Import", 64, 22)
    importBtn:SetPoint("RIGHT", diagBtn, "LEFT", -4, 0)
    importBtn:SetScript("OnClick", function() ns.Dialogs:ShowShareDialog("import") end)

    local shareBtn = Theme.CreateFlatButton(titleBar, L.SHARE_BTN or "Share", 64, 22)
    shareBtn:SetPoint("RIGHT", importBtn, "LEFT", -4, 0)
    shareBtn:SetScript("OnClick", function() ns.Dialogs:ShowShareDialog("export") end)

    local exportTxtBtn = Theme.CreateFlatButton(titleBar, L.EXPORT_TXT_BTN or "TXT", 60, 22)
    exportTxtBtn:SetPoint("RIGHT", shareBtn, "LEFT", -4, 0)
    exportTxtBtn:SetScript("OnClick", function() ns.Dialogs:ShowExportTxtDialog("page") end)

    -- Left Sidebar
    local sidebar = ns.Sidebar:Create(f)
    sidebar:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -30)
    sidebar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 24)
    f.sidebar = sidebar

    -- Right Workspace Header (Title + Mode + Format + QuickBar + Undo + Lock)
    local workHeader = CreateFrame("Frame", nil, f, "BackdropTemplate")
    workHeader:SetHeight(34)
    workHeader:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", 0, 0)
    workHeader:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -30)
    Theme.ApplyBackdrop(workHeader, Theme.Colors.bgToolbar, Theme.Colors.border)

    local titleInput = Theme.CreateFlatEditBox(workHeader, 170, 24, L.UNTITLED or "Untitled")
    titleInput:SetPoint("LEFT", 8, 0)
    f.titleInput = titleInput
    if ns.LinkHook then
        ns.LinkHook:RegisterEditBox(titleInput, { multiline = false })
    end
    titleInput:HookScript("OnMouseDown", function(selfBox)
        if f.Raise then f:Raise() end
        if _G.GetCurrentKeyBoardFocus then
            local cur = _G.GetCurrentKeyBoardFocus()
            if cur and cur ~= selfBox and cur.ClearFocus then
                pcall(cur.ClearFocus, cur)
            end
        end
        selfBox:SetFocus()
    end)

    -- Persist edits made to the active page's title input box.
    local function commitTitle()
        local page = ns.NoteManager:GetActivePage()
        if page and not page.locked then
            local val = titleInput:GetText() or ""
            if val ~= page.title then
                ns.NoteManager:RenamePage(page.id, val)
            end
        end
    end
    titleInput:SetScript("OnEditFocusLost", commitTitle)
    titleInput:SetScript("OnEnterPressed", function(selfBox)
        commitTitle()
        selfBox:ClearFocus()
    end)

    local lockBtn = Theme.CreateFlatButton(workHeader, L.UNLOCKED or "Editable", 54, 22)
    lockBtn:SetPoint("RIGHT", -6, 0)
    lockBtn:SetScript("OnClick", function()
        local page = ns.NoteManager:GetActivePage()
        if page then
            ns.NoteManager:ToggleLock(page.id)
        end
    end)
    f.lockBtn = lockBtn

    local undoBtn = Theme.CreateFlatButton(workHeader, L.UNDO or "Undo", 44, 22)
    undoBtn:SetPoint("RIGHT", lockBtn, "LEFT", -4, 0)
    undoBtn:SetScript("OnClick", function()
        local page = ns.NoteManager:GetActivePage()
        if page then
            ns.NoteManager:Undo(page.id)
        end
    end)
    f.undoBtn = undoBtn

    local quickToggleBtn = Theme.CreateFlatButton(workHeader, L.QUICK_BAR_SHOW or "Quick", 56, 22)
    quickToggleBtn:SetPoint("RIGHT", undoBtn, "LEFT", -4, 0)
    quickToggleBtn:SetScript("OnClick", function()
        local vis = not ns.Storage:GetQuickBarVisible()
        ns.Storage:SetQuickBarVisible(vis)
        self:UpdateWorkspaceLayout()
    end)
    f.quickToggleBtn = quickToggleBtn

    local formatBtn = Theme.CreateFlatButton(workHeader, L.FORMAT_PLAIN or "Plain", 62, 22)
    formatBtn:SetPoint("RIGHT", quickToggleBtn, "LEFT", -4, 0)
    formatBtn:SetScript("OnClick", function()
        local cur = ns.Storage:GetSetting("insertFormat")
        ns.Storage:SetSetting("insertFormat", cur == "link" and "plain" or "link")
        self:RefreshHeaderAndStatus()
    end)
    f.formatBtn = formatBtn

    local modeBtn = Theme.CreateFlatButton(workHeader, L.MODE_TEXT or "Text", 64, 22)
    modeBtn:SetPoint("RIGHT", formatBtn, "LEFT", -4, 0)
    modeBtn:SetScript("OnClick", function()
        local page = ns.NoteManager:GetActivePage()
        if not page then
            return
        end
        if page.locked then
            self:ShowStatusNotice(L.STATUS_READONLY or "Locked", "warn")
            return
        end
        local targetMode = (page.mode == "checklist") and "text" or "checklist"
        ns.NoteManager:ConvertMode(page.id, targetMode)
    end)
    f.modeBtn = modeBtn

    titleInput:SetPoint("RIGHT", modeBtn, "LEFT", -8, 0)

    -- Quick Insert Bar
    local quickBar = ns.QuickInsertBar:Create(f)
    quickBar:SetPoint("TOPLEFT", workHeader, "BOTTOMLEFT", 0, 0)
    quickBar:SetPoint("TOPRIGHT", workHeader, "BOTTOMRIGHT", 0, 0)
    f.quickBar = quickBar

    -- Dual Editors
    local textEditor = ns.TextEditor:Create(f)
    local checklistEditor = ns.ChecklistEditor:Create(f)
    f.textEditor = textEditor
    f.checklistEditor = checklistEditor

    -- Bottom Status Bar
    local statusBar = CreateFrame("Frame", nil, f, "BackdropTemplate")
    statusBar:SetHeight(24)
    statusBar:SetPoint("BOTTOMLEFT", 0, 0)
    statusBar:SetPoint("BOTTOMRIGHT", 0, 0)
    Theme.ApplyBackdrop(statusBar, Theme.Colors.bgToolbar, Theme.Colors.border)

    local statusLeft = statusBar:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    statusLeft:SetPoint("LEFT", 10, 0)
    statusLeft:SetJustifyH("LEFT")
    f.statusLeft = statusLeft

    local statusRight = statusBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statusRight:SetPoint("RIGHT", -24, 0)
    statusRight:SetJustifyH("RIGHT")
    f.statusRight = statusRight

    -- Bottom-Right Resize Grip
    local resizeBtn = CreateFrame("Button", nil, f)
    resizeBtn:SetSize(16, 16)
    resizeBtn:SetPoint("BOTTOMRIGHT", -2, 2)
    resizeBtn:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    resizeBtn:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    resizeBtn:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    resizeBtn:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
    resizeBtn:SetScript("OnMouseUp", function()
        f:StopMovingOrSizing()
        self:PersistWindowState()
    end)

    -- Hide popovers/menus and trim inactive undo snapshots on window hide
    f:SetScript("OnHide", function()
        ns.Dialogs:HideContextMenu()
        ns.Dialogs:HidePopover()
        if ns.NoteManager and ns.NoteManager.TrimUndoStacks then
            ns.NoteManager:TrimUndoStacks(ns.NoteManager:GetActivePageId(), 5)
        end
    end)

    self.frame = f
    self:BindEvents()
    self:UpdateWorkspaceLayout()
    self:LoadActivePage()
    f:Hide()
    return f
end

-- Save the main window's current anchor point, offset, and dimensions to character storage.
function MainFrame:PersistWindowState()
    if not self.frame or not ns.Storage then
        return
    end
    local point, _, relPoint, x, y = self.frame:GetPoint()
    local w, h = self.frame:GetSize()
    ns.Storage:SaveWindowState(point, relPoint, x, y, w, h)
end

-- Reset the main window to its default center position and dimensions.
function MainFrame:ResetPosition()
    if not self.frame then
        return
    end
    ns.Storage:ResetWindowState()
    local ws = ns.Storage:GetWindowState()
    self.frame:ClearAllPoints()
    self.frame:SetSize(ws.width, ws.height)
    self.frame:SetPoint(ws.point, UIParent, ws.relPoint, ws.x, ws.y)
end

-- Re-anchor the text and checklist editors when the quick-insert bar is toggled.
function MainFrame:UpdateWorkspaceLayout()
    local f = self.frame
    if not f then
        return
    end
    local showQuick = ns.Storage:GetQuickBarVisible()
    local topAnchor = showQuick and f.quickBar or f.sidebar
    if showQuick then
        f.quickBar:Show()
    else
        f.quickBar:Hide()
    end
    f.quickToggleBtn:SetActiveStyle(showQuick)

    local editors = { f.textEditor, f.checklistEditor }
    for i = 1, #editors do
        local ed = editors[i]
        ed:ClearAllPoints()
        if showQuick then
            ed:SetPoint("TOPLEFT", f.quickBar, "BOTTOMLEFT", 0, 0)
            ed:SetPoint("TOPRIGHT", f.quickBar, "BOTTOMRIGHT", 0, 0)
        else
            ed:SetPoint("TOPLEFT", f.sidebar, "TOPRIGHT", 0, -34)
            ed:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -64)
        end
        ed:SetPoint("BOTTOM", f, "BOTTOM", 0, 24)
    end
end

-- Load the currently active page into the title bar, appropriate editor, sidebar, and status bar.
function MainFrame:LoadActivePage()
    local f = self.frame
    if not f or not ns.NoteManager then
        return
    end
    local page = ns.NoteManager:GetActivePage()
    if not page then
        return
    end

    f.titleInput:SetText(page.title or "")
    f.titleInput:EnableMouse(not page.locked)

    if page.mode == "checklist" then
        f.textEditor:Hide()
        f.checklistEditor:Show()
        f.checklistEditor:LoadPage(page)
    else
        f.checklistEditor:Hide()
        f.textEditor:Show()
        f.textEditor:LoadPage(page)
    end

    f.sidebar:Refresh()
    self:RefreshHeaderAndStatus()
end

-- Refresh workspace header toggle states, debug/error badge, and bottom status metrics.
function MainFrame:RefreshHeaderAndStatus()
    local f = self.frame
    if not f or not ns.NoteManager then
        return
    end
    local L = ns.L or {}
    local page = ns.NoteManager:GetActivePage()
    if not page then
        return
    end

    local isChecklist = (page.mode == "checklist")
    f.modeBtn:SetButtonText(isChecklist and (L.MODE_CHECKLIST or "Checklist") or (L.MODE_TEXT or "Text"))
    f.modeBtn:SetActiveStyle(isChecklist)

    local fmt = ns.Storage:GetSetting("insertFormat")
    local fmtLabel = (fmt == "link") and (L.FORMAT_LINK or "Link") or (L.FORMAT_PLAIN or "Plain")
    f.formatBtn:SetButtonText(fmtLabel)
    f.formatBtn:SetActiveStyle(fmt == "link")

    f.lockBtn:SetButtonText(page.locked and (L.LOCKED or "Locked") or (L.UNLOCKED or "Editable"))
    f.lockBtn:SetActiveStyle(not not page.locked)

    -- Debug / Error highlight
    local isDbg = ns.Logger and ns.Logger:IsDebugMode()
    if (ns.errorCount or 0) > 0 then
        f.diagBtn:SetButtonText((L.DEBUG_BTN or "Debug") .. "(" .. tostring(ns.errorCount) .. ")")
        f.diagBtn:SetBackdropBorderColor(ns.Theme.Colors.danger[1], ns.Theme.Colors.danger[2], ns.Theme.Colors.danger[3], 1)
    else
        f.diagBtn:SetButtonText(L.DEBUG_BTN or "Debug")
        f.diagBtn:SetActiveStyle(isDbg)
    end

    local metricText
    if isChecklist then
        local done, total = ns.NoteManager:GetChecklistProgress(page)
        metricText = string.format(L.STATUS_ITEMS or "%d/%d", done, total)
    else
        metricText = string.format(L.STATUS_CHARS or "%d/%d", #(page.text or ""), ns.MAX_TEXT_LENGTH or 16000)
    end

    local savedText = string.format(L.STATUS_SAVED or "Saved %s", ns.FormatTime(page.updatedAt))
    local fmtStatus = string.format(L.STATUS_FORMAT or "Format: %s", fmtLabel)
    local dbgTag = isDbg and ("  |cff4fc3f7" .. (L.STATUS_DEBUG_ON or "[DEBUG]") .. "|r") or ""
    f.statusLeft:SetText(string.format("%s  |  %s  |  %s%s", metricText, savedText, fmtStatus, dbgTag))
end

-- Display a color-coded status notice on the right side of the bottom status bar.
function MainFrame:ShowStatusNotice(msg, kind)
    local f = self.frame
    if not f then
        return
    end
    local Theme = ns.Theme
    local c = Theme.Colors.accent
    if kind == "warn" then
        c = Theme.Colors.warn
    elseif kind == "error" then
        c = Theme.Colors.danger
    elseif kind == "success" then
        c = Theme.Colors.success
    end
    f.statusRight:SetTextColor(c[1], c[2], c[3], 1)
    f.statusRight:SetText(tostring(msg or ""))
end

-- Subscribe the main window to internal EventBus notifications for live UI updates.
function MainFrame:BindEvents()
    local EB = ns.EventBus
    if not EB then
        return
    end
    EB:Register("PAGES_CHANGED", function()
        if self.frame and self.frame.sidebar then
            self.frame.sidebar:Refresh()
        end
    end)
    EB:Register("ACTIVE_PAGE_CHANGED", function()
        self:LoadActivePage()
    end)
    EB:Register("PAGE_UPDATED", function(page, reason)
        local active = ns.NoteManager:GetActivePage()
        if not active or not page or active.id ~= page.id then
            return
        end
        if reason ~= "text" then
            self:LoadActivePage()
        else
            self:RefreshHeaderAndStatus()
        end
    end)
    EB:Register("EDITOR_TEXT_TYPING", function()
        self:RefreshHeaderAndStatus()
    end)
    EB:Register("DEBUG_MODE_CHANGED", function()
        self:RefreshHeaderAndStatus()
    end)
    EB:Register("STATUS_NOTICE", function(msg, kind)
        self:ShowStatusNotice(msg, kind)
    end)
    EB:Register("ERROR_CAPTURED", function()
        self:RefreshHeaderAndStatus()
        local L = ns.L or {}
        self:ShowStatusNotice(string.format(L.STATUS_ERROR_NOTICE or "Errors: %d", ns.errorCount or 1), "error")
    end)
end

-- Resolve the default open page according to settings and show the main window.
function MainFrame:Show()
    local f = self:Create()
    -- Apply default open page rule when reopening
    local targetId = ns.NoteManager:ResolveDefaultOpenPageId()
    if targetId then
        ns.NoteManager:SetActivePage(targetId)
    end
    f:Show()
end

-- Toggle the main window between shown and hidden states.
function MainFrame:Toggle()
    local f = self:Create()
    if f:IsShown() then
        f:Hide()
    else
        self:Show()
    end
end

-- Return the primary EditBox for the currently active editor mode.
function MainFrame:GetActiveEditorBox()
    local f = self.frame
    if not f then
        return nil
    end
    local page = ns.NoteManager and ns.NoteManager:GetActivePage()
    if page and page.mode == "checklist" then
        return f.checklistEditor:GetDefaultEditBox()
    end
    return f.textEditor:GetEditBox()
end

ns.MainFrame = MainFrame
return MainFrame
