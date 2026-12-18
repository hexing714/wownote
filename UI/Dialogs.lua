local _, ns = ...
if type(ns) ~= "table" then
    ns = _G and _G.WowNote or {}
end

local Dialogs = {
    _confirmFrame = nil,
    _renameFrame = nil,
    _contextMenu = nil,
    _popover = nil,
    _diagFrame = nil,
    _settingsFrame = nil,
    _exportTxtFrame = nil,
    _shareFrame = nil,
    _receiveShareFrame = nil,
}

--------------------------------------------------------------------------------
-- 1. Confirm Delete Modal
--------------------------------------------------------------------------------
-- Show a modal confirmation dialog before permanently deleting a note page.
function Dialogs:ShowConfirmDelete(pageTitle, onConfirm)
    local Theme = ns.Theme
    local L = ns.L or {}

    if not self._confirmFrame then
        local f = CreateFrame("Frame", "WowNoteConfirmDialog", UIParent, "BackdropTemplate")
        f:SetSize(340, 130)
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        f:EnableMouse(true)
        Theme.ApplyBackdrop(f, Theme.Colors.bgMain, Theme.Colors.danger)

        local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOPLEFT", 14, -12)
        title:SetText(L.CONFIRM_DELETE_TITLE or "Delete Page")
        f.titleText = title

        local msg = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        msg:SetPoint("TOPLEFT", 14, -38)
        msg:SetPoint("TOPRIGHT", -14, -38)
        msg:SetJustifyH("LEFT")
        f.msgText = msg

        local btnOk = Theme.CreateFlatButton(f, L.BTN_CONFIRM or "Confirm", 90, 26, { bg = Theme.Colors.danger })
        btnOk:SetPoint("BOTTOMRIGHT", -14, 12)
        f.btnOk = btnOk

        local btnCancel = Theme.CreateFlatButton(f, L.BTN_CANCEL or "Cancel", 90, 26)
        btnCancel:SetPoint("RIGHT", btnOk, "LEFT", -8, 0)
        btnCancel:SetScript("OnClick", function() f:Hide() end)

        self._confirmFrame = f
    end

    local f = self._confirmFrame
    f.msgText:SetText(string.format(L.CONFIRM_DELETE_MSG or "Delete %s?", tostring(pageTitle or "")))
    f.btnOk:SetScript("OnClick", function()
        f:Hide()
        if onConfirm then
            ns.SafeCall("ConfirmDelete", onConfirm)
        end
    end)
    f:Show()
end

--------------------------------------------------------------------------------
-- 2. Rename Page Modal
--------------------------------------------------------------------------------
-- Show a modal dialog with a pre-selected input box to rename a note page.
function Dialogs:ShowRenameDialog(currentTitle, onConfirm)
    local Theme = ns.Theme
    local L = ns.L or {}

    if not self._renameFrame then
        local f = CreateFrame("Frame", "WowNoteRenameDialog", UIParent, "BackdropTemplate")
        f:SetSize(340, 120)
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        f:EnableMouse(true)
        Theme.ApplyBackdrop(f, Theme.Colors.bgMain, Theme.Colors.borderAccent)

        local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOPLEFT", 14, -12)
        title:SetText(L.RENAME_TITLE or "Rename Page")

        local input = Theme.CreateFlatEditBox(f, 312, 26, "")
        input:SetPoint("TOPLEFT", 14, -38)
        f.input = input

        local btnOk = Theme.CreateFlatButton(f, L.BTN_CONFIRM or "Confirm", 90, 26, { bg = Theme.Colors.bgButtonAct })
        btnOk:SetPoint("BOTTOMRIGHT", -14, 12)
        f.btnOk = btnOk

        local btnCancel = Theme.CreateFlatButton(f, L.BTN_CANCEL or "Cancel", 90, 26)
        btnCancel:SetPoint("RIGHT", btnOk, "LEFT", -8, 0)
        btnCancel:SetScript("OnClick", function() f:Hide() end)

        self._renameFrame = f
    end

    local f = self._renameFrame
    -- Submit the entered page title and close the rename dialog.
    local function submit()
        local val = f.input:GetText()
        f:Hide()
        if onConfirm then
            ns.SafeCall("RenameDialog", onConfirm, val)
        end
    end

    f.input:SetText(currentTitle or "")
    f.input:SetScript("OnEnterPressed", submit)
    f.btnOk:SetScript("OnClick", submit)
    f:Show()
    f.input:SetFocus()
    f.input:HighlightText()
end

--------------------------------------------------------------------------------
-- 3. Lightweight Pooled Context Menu (Zero-Taint alternative to UIDropDownMenu)
--------------------------------------------------------------------------------
-- Hide the pooled right-click context menu if currently open.
function Dialogs:HideContextMenu()
    if self._contextMenu then
        self._contextMenu:Hide()
    end
end

-- Display a lightweight, zero-taint pooled context menu anchored to the target frame.
function Dialogs:ShowContextMenu(anchor, items)
    local Theme = ns.Theme
    if not self._contextMenu then
        local m = CreateFrame("Frame", "WowNoteContextMenu", UIParent, "BackdropTemplate")
        m:SetFrameStrata("TOOLTIP")
        m:EnableMouse(true)
        Theme.ApplyBackdrop(m, Theme.Colors.bgToolbar, Theme.Colors.borderAccent)

        m._pool = ns.CreateFramePool(function()
            local b = CreateFrame("Button", nil, m, "BackdropTemplate")
            b:SetHeight(22)
            local lbl = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            lbl:SetPoint("LEFT", 10, 0)
            lbl:SetJustifyH("LEFT")
            b.label = lbl
            b:SetScript("OnEnter", function(selfBtn)
                Theme.ApplyBackdrop(selfBtn, Theme.Colors.bgItemHover, Theme.Colors.bgItemHover)
            end)
            b:SetScript("OnLeave", function(selfBtn)
                selfBtn:SetBackdrop(nil)
            end)
            b:SetScript("OnClick", function(selfBtn)
                local item = selfBtn._item
                m:Hide()
                if item and item.onClick then
                    ns.SafeCall("ContextMenu:" .. tostring(item.text), item.onClick)
                end
            end)
            return b
        end, function(b)
            b._item = nil
            b:SetBackdrop(nil)
        end)

        -- Auto-hide when clicking outside (via global mouse down hook or ESC)
        m:SetScript("OnHide", function(selfM)
            selfM._pool:ReleaseAll()
        end)
        self._contextMenu = m
    end

    local m = self._contextMenu
    m._pool:ReleaseAll()

    local width = 160
    local yOffset = -6
    for i = 1, #items do
        local item = items[i]
        local b = m._pool:Acquire()
        b._item = item
        b:SetWidth(width - 8)
        b:SetPoint("TOPLEFT", m, "TOPLEFT", 4, yOffset)
        b.label:SetText(item.text or "")
        if item.danger then
            b.label:SetTextColor(Theme.Colors.danger[1], Theme.Colors.danger[2], Theme.Colors.danger[3], 1)
        else
            b.label:SetTextColor(Theme.Colors.textPrimary[1], Theme.Colors.textPrimary[2], Theme.Colors.textPrimary[3], 1)
        end
        yOffset = yOffset - 22
    end

    m:SetSize(width, math.abs(yOffset) + 6)
    m:ClearAllPoints()
    if anchor then
        m:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 10, -2)
    else
        m:SetPoint("CENTER")
    end
    m:Show()
end

--------------------------------------------------------------------------------
-- 4. Reusable Pooled Popover Selector (Quests, Auras, Party, Recent)
--------------------------------------------------------------------------------
-- Hide the pooled popover selector if currently open.
function Dialogs:HidePopover()
    if self._popover then
        self._popover:Hide()
    end
end

-- Display a filterable pooled popover list for selecting quests, auras, party members, or recent items.
function Dialogs:ShowPopover(anchor, titleText, items, opts)
    opts = opts or {}
    local Theme = ns.Theme
    local L = ns.L or {}

    if not self._popover then
        local p = CreateFrame("Frame", "WowNotePopover", UIParent, "BackdropTemplate")
        p:SetSize(280, 310)
        p:SetFrameStrata("DIALOG")
        p:EnableMouse(true)
        Theme.ApplyBackdrop(p, Theme.Colors.bgMain, Theme.Colors.borderAccent)

        local title = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOPLEFT", 10, -10)
        p.title = title

        local closeBtn = Theme.CreateFlatButton(p, "X", 22, 20)
        closeBtn:SetPoint("TOPRIGHT", -6, -6)
        closeBtn:SetScript("OnClick", function() p:Hide() end)

        local filterBox = Theme.CreateFlatEditBox(p, 260, 22, L.SEARCH_PLACEHOLDER or "Filter...")
        filterBox:SetPoint("TOPLEFT", 10, -32)
        p.filterBox = filterBox

        local actionBtn = Theme.CreateFlatButton(p, "", 260, 22, { bg = Theme.Colors.bgButtonAct })
        actionBtn:SetPoint("TOPLEFT", 10, -58)
        actionBtn:Hide()
        p.actionBtn = actionBtn

        local scroll = CreateFrame("ScrollFrame", nil, p, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 8, -60)
        scroll:SetPoint("BOTTOMRIGHT", -26, 8)
        p.scroll = scroll

        local content = CreateFrame("Frame", nil, scroll)
        content:SetSize(242, 200)
        scroll:SetScrollChild(content)
        p.content = content

        local emptyText = content:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        emptyText:SetPoint("TOPLEFT", 6, -8)
        emptyText:Hide()
        p.emptyText = emptyText

        p._pool = ns.CreateFramePool(function()
            local row = CreateFrame("Button", nil, content, "BackdropTemplate")
            row:SetSize(240, 24)
            Theme.ApplyBackdrop(row, Theme.Colors.bgItem, Theme.Colors.border)
            local lbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            lbl:SetPoint("LEFT", 8, 0)
            lbl:SetPoint("RIGHT", -8, 0)
            lbl:SetJustifyH("LEFT")
            row.label = lbl
            row:SetScript("OnEnter", function(selfRow)
                Theme.ApplyBackdrop(selfRow, Theme.Colors.bgItemHover, Theme.Colors.borderAccent)
            end)
            row:SetScript("OnLeave", function(selfRow)
                Theme.ApplyBackdrop(selfRow, Theme.Colors.bgItem, Theme.Colors.border)
            end)
            row:SetScript("OnClick", function(selfRow)
                local item = selfRow._item
                if not p._keepOpen then
                    p:Hide()
                end
                if item and item.onClick then
                    ns.SafeCall("Popover:ItemClick", item.onClick, item)
                end
            end)
            return row
        end, function(row)
            row._item = nil
        end)

        p:SetScript("OnHide", function(selfP)
            selfP._pool:ReleaseAll()
            selfP._items = nil
        end)

        self._popover = p
    end

    local p = self._popover
    p.title:SetText(titleText or "")
    p.filterBox:SetText("")

    if opts.headerAction then
        p.actionBtn:SetButtonText(opts.headerAction.text or "")
        p.actionBtn:SetScript("OnClick", function()
            p:Hide()
            if opts.headerAction.onClick then
                ns.SafeCall("Popover:HeaderAction", opts.headerAction.onClick)
            end
        end)
        p.actionBtn:Show()
        p.scroll:SetPoint("TOPLEFT", 8, -86)
    else
        p.actionBtn:Hide()
        p.scroll:SetPoint("TOPLEFT", 8, -60)
    end

    p._keepOpen = not not opts.keepOpen
    p._items = items

    -- Filter and render popover item rows into pooled buttons.
    local function renderRows(filterText)
        p._pool:ReleaseAll()
        local q = ns.Trim(filterText or ""):lower()
        local y = -2
        local shown = 0
        local list = p._items or {}
        for i = 1, #list do
            local item = list[i]
            local label = item.label or item.name or ""
            if q == "" or label:lower():find(q, 1, true) then
                local row = p._pool:Acquire()
                row._item = item
                row:SetPoint("TOPLEFT", p.content, "TOPLEFT", 0, y)
                row.label:SetText(label)
                y = y - 26
                shown = shown + 1
            end
        end
        p.content:SetHeight(math.max(40, math.abs(y) + 6))
        if shown == 0 then
            p.emptyText:SetText(opts.emptyText or "(Empty)")
            p.emptyText:Show()
        else
            p.emptyText:Hide()
        end
    end

    p.filterBox:SetScript("OnTextChanged", function(selfBox)
        renderRows(selfBox:GetText())
    end)

    renderRows("")

    p:ClearAllPoints()
    if anchor then
        p:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
    else
        p:SetPoint("CENTER")
    end
    p:Show()
end

--------------------------------------------------------------------------------
-- 5. Settings Dialog
--------------------------------------------------------------------------------
-- Show the addon settings dialog for default open mode, capture options, and debug mode.
function Dialogs:ShowSettingsDialog()
    local Theme = ns.Theme
    local L = ns.L or {}
    local Storage = ns.Storage

    if not self._settingsFrame then
        local f = CreateFrame("Frame", "WowNoteSettingsDialog", UIParent, "BackdropTemplate")
        f:SetSize(360, 260)
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        f:EnableMouse(true)
        f:SetMovable(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        Theme.ApplyBackdrop(f, Theme.Colors.bgMain, Theme.Colors.borderAccent)

        local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 14, -12)
        title:SetText(L.SETTINGS_TITLE or "Settings")

        local closeBtn = Theme.CreateFlatButton(f, "X", 24, 22)
        closeBtn:SetPoint("TOPRIGHT", -8, -8)
        closeBtn:SetScript("OnClick", function() f:Hide() end)

        -- Default open mode selector
        local openLbl = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        openLbl:SetPoint("TOPLEFT", 14, -46)
        openLbl:SetText(L.SET_OPEN_MODE or "Default Open Page:")

        f._modeButtons = {}
        local modes = {
            { key = "latest_created", label = L.SET_OPEN_CREATED or "Newest" },
            { key = "latest_updated", label = L.SET_OPEN_UPDATED or "Edited" },
            { key = "last_viewed",    label = L.SET_OPEN_VIEWED or "Last Viewed" },
        }
        for i = 1, #modes do
            local m = modes[i]
            local b = Theme.CreateFlatButton(f, m.label, 104, 24)
            b:SetPoint("TOPLEFT", 14 + (i - 1) * 110, -66)
            b:SetScript("OnClick", function()
                Storage:SetSetting("defaultOpenMode", m.key)
                f:RefreshState()
            end)
            f._modeButtons[m.key] = b
        end

        -- Create a checkbox toggle row inside the settings dialog.
        local function createToggle(y, labelText, getFn, setFn)
            local cb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
            cb:SetSize(24, 24)
            cb:SetPoint("TOPLEFT", 12, y)
            local lbl = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            lbl:SetPoint("LEFT", cb, "RIGHT", 4, 0)
            lbl:SetText(labelText)
            cb:SetScript("OnClick", function(selfCb)
                setFn(selfCb:GetChecked())
                f:RefreshState()
            end)
            return { cb = cb, getFn = getFn }
        end

        f._toggles = {
            createToggle(-104, L.SET_REALM_NAME or "Include realm name",
                function() return Storage:GetSetting("includeRealmName") end,
                function(v) Storage:SetSetting("includeRealmName", not not v) end),
            createToggle(-134, L.SET_NPC_COORDS or "Include NPC coords",
                function() return Storage:GetSetting("includeCoordsOnNpc") end,
                function(v) Storage:SetSetting("includeCoordsOnNpc", not not v) end),
            createToggle(-164, L.SET_DEBUG_MODE or "Enable Debug Mode",
                function() return ns.Logger and ns.Logger:IsDebugMode() end,
                function(v) if ns.Logger then ns.Logger:SetDebugMode(v) end end),
        }

        local diagBtn = Theme.CreateFlatButton(f, L.DIAG_TITLE or "Open Diagnostics", 200, 26, { bg = Theme.Colors.bgButtonAct })
        diagBtn:SetPoint("BOTTOMLEFT", 14, 14)
        diagBtn:SetScript("OnClick", function()
            f:Hide()
            Dialogs:ShowDiagWindow("dump")
        end)

        local okBtn = Theme.CreateFlatButton(f, L.BTN_CLOSE or "Close", 80, 26)
        okBtn:SetPoint("BOTTOMRIGHT", -14, 14)
        okBtn:SetScript("OnClick", function() f:Hide() end)

        -- Synchronize settings dialog button highlights and checkboxes with persisted values.
        function f:RefreshState()
            local curMode = Storage:GetSetting("defaultOpenMode")
            for k, btn in pairs(self._modeButtons) do
                btn:SetActiveStyle(k == curMode)
            end
            for i = 1, #self._toggles do
                self._toggles[i].cb:SetChecked(not not self._toggles[i].getFn())
            end
        end

        self._settingsFrame = f
    end

    self._settingsFrame:RefreshState()
    self._settingsFrame:Show()
end

--------------------------------------------------------------------------------
-- 6. Diagnostics & Copyable Bug Report Window (/wn diag & /wn dump)
--------------------------------------------------------------------------------
-- Show the diagnostics and copyable bug report window (/wn diag and /wn dump).
function Dialogs:ShowDiagWindow(initialTab)
    local Theme = ns.Theme
    local L = ns.L or {}

    if not self._diagFrame then
        local f = CreateFrame("Frame", "WowNoteDiagFrame", UIParent, "BackdropTemplate")
        f:SetSize(640, 440)
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        f:EnableMouse(true)
        f:SetMovable(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        Theme.ApplyBackdrop(f, Theme.Colors.bgMain, Theme.Colors.borderAccent)

        local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 14, -10)
        title:SetText(L.DIAG_TITLE or "wownote Diagnostics & Bug Report")

        local closeBtn = Theme.CreateFlatButton(f, "X", 24, 22)
        closeBtn:SetPoint("TOPRIGHT", -8, -8)
        closeBtn:SetScript("OnClick", function() f:Hide() end)

        local hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        hint:SetPoint("TOPLEFT", 14, -34)
        hint:SetTextColor(Theme.Colors.accent[1], Theme.Colors.accent[2], Theme.Colors.accent[3], 1)
        hint:SetText(L.DIAG_HINT or "Select All -> Ctrl+C to copy report")

        -- Tabs
        f._currentTab = "dump"
        f._tabButtons = {}
        local tabs = {
            { key = "dump",   label = L.DIAG_TAB_DUMP or "Bug Report" },
            { key = "logs",   label = L.DIAG_TAB_LOGS or "Live Logs" },
            { key = "errors", label = L.DIAG_TAB_ERRORS or "Errors Only" },
        }
        for i = 1, #tabs do
            local t = tabs[i]
            local tb = Theme.CreateFlatButton(f, t.label, 150, 24)
            tb:SetPoint("TOPLEFT", 14 + (i - 1) * 156, -54)
            tb:SetScript("OnClick", function()
                f._currentTab = t.key
                f:RefreshContent()
            end)
            f._tabButtons[t.key] = tb
        end

        -- Scrollable Copyable EditBox
        local scrollBg = CreateFrame("Frame", nil, f, "BackdropTemplate")
        scrollBg:SetPoint("TOPLEFT", 14, -84)
        scrollBg:SetPoint("BOTTOMRIGHT", -14, 46)
        Theme.ApplyBackdrop(scrollBg, Theme.Colors.bgInput, Theme.Colors.border)

        local scroll = CreateFrame("ScrollFrame", nil, scrollBg, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 6, -6)
        scroll:SetPoint("BOTTOMRIGHT", -26, 6)

        local editBox = CreateFrame("EditBox", nil, scroll)
        editBox:SetMultiLine(true)
        editBox:SetAutoFocus(false)
        editBox:SetFontObject("ChatFontSmall")
        editBox:SetWidth(570)
        editBox:SetScript("OnEscapePressed", function(selfBox) selfBox:ClearFocus() end)
        scroll:SetScrollChild(editBox)
        f.editBox = editBox

        -- Bottom Action Buttons
        local copyBtn = Theme.CreateFlatButton(f, L.BTN_COPY_ALL or "Select All (Ctrl+C)", 150, 26, { bg = Theme.Colors.bgButtonAct })
        copyBtn:SetPoint("BOTTOMLEFT", 14, 12)
        copyBtn:SetScript("OnClick", function()
            f.editBox:SetFocus()
            f.editBox:HighlightText()
        end)

        local debugBtn = Theme.CreateFlatButton(f, L.BTN_TOGGLE_DEBUG or "Debug Mode", 130, 26)
        debugBtn:SetPoint("LEFT", copyBtn, "RIGHT", 8, 0)
        debugBtn:SetScript("OnClick", function()
            if ns.Logger then
                ns.Logger:SetDebugMode(not ns.Logger:IsDebugMode())
            end
            f:RefreshContent()
        end)
        f.debugBtn = debugBtn

        local testBtn = Theme.CreateFlatButton(f, L.BTN_RUN_TEST or "Run Self-Test", 110, 26)
        testBtn:SetPoint("LEFT", debugBtn, "RIGHT", 8, 0)
        testBtn:SetScript("OnClick", function()
            if ns.SelfTest then
                ns.SelfTest:Run()
            end
            f._currentTab = "dump"
            f:RefreshContent()
        end)

        local clearBtn = Theme.CreateFlatButton(f, L.BTN_CLEAR or "Clear", 80, 26)
        clearBtn:SetPoint("LEFT", testBtn, "RIGHT", 8, 0)
        clearBtn:SetScript("OnClick", function()
            if ns.Logger then
                ns.Logger:Clear()
            end
            f:RefreshContent()
        end)

        -- Refresh the diagnostics EditBox content for the active tab (dump, logs, or errors).
        function f:RefreshContent()
            for k, btn in pairs(self._tabButtons) do
                btn:SetActiveStyle(k == self._currentTab)
            end
            local isDbg = ns.Logger and ns.Logger:IsDebugMode()
            self.debugBtn:SetActiveStyle(isDbg)
            self.debugBtn:SetButtonText((L.BTN_TOGGLE_DEBUG or "Debug") .. ": " .. (isDbg and "ON" or "OFF"))

            local text = ""
            if ns.Logger then
                if self._currentTab == "dump" then
                    text = ns.Logger:ExportBugReport(120)
                elseif self._currentTab == "errors" then
                    local errs = ns.Logger:GetErrors()
                    local lines = {}
                    for i = 1, #errs do
                        lines[i] = ns.Logger:FormatEntry(errs[i], false)
                    end
                    text = (#lines > 0) and table.concat(lines, "\n") or "(No errors or warnings recorded)"
                else
                    local logs = ns.Logger:GetEntries("ALL")
                    local lines = {}
                    for i = 1, #logs do
                        lines[i] = ns.Logger:FormatEntry(logs[i], false)
                    end
                    text = (#lines > 0) and table.concat(lines, "\n") or "(No logs recorded)"
                end
            end
            self.editBox:SetText(text)
            self.editBox:SetCursorPosition(0)
        end

        -- Live-update the diagnostics log view when a new log entry arrives while open.
        local function onLogAdded()
            if f:IsShown() and f._currentTab ~= "dump" then
                f:RefreshContent()
            end
        end

        f:SetScript("OnShow", function()
            if ns.EventBus then
                ns.EventBus:Register("LOG_ADDED", onLogAdded)
            end
        end)

        -- Release large report text and unregister listener when closed
        f:SetScript("OnHide", function()
            if ns.EventBus then
                ns.EventBus:Unregister("LOG_ADDED", onLogAdded)
            end
            f.editBox:SetText("")
        end)

        self._diagFrame = f
    end

    local f = self._diagFrame
    if initialTab then
        f._currentTab = initialTab
    end
    f:RefreshContent()
    f:Show()
    if initialTab == "dump" then
        f.editBox:SetFocus()
        f.editBox:HighlightText()
    end
end

--------------------------------------------------------------------------------
-- 7. Export to TXT Dialog (Current Page or All Pages -> note.txt)
--------------------------------------------------------------------------------
-- Show the TXT export dialog supporting single-page or full-notebook export to note.txt.
function Dialogs:ShowExportTxtDialog(initialScope)
    local Theme = ns.Theme
    local L = ns.L or {}

    if not self._exportTxtFrame then
        local f = CreateFrame("Frame", "WowNoteExportTxtFrame", UIParent, "BackdropTemplate")
        f:SetSize(600, 420)
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        f:EnableMouse(true)
        f:SetMovable(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        Theme.ApplyBackdrop(f, Theme.Colors.bgMain, Theme.Colors.borderAccent)

        local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 14, -10)
        title:SetText(L.EXPORT_TXT_TITLE or "Export Note to TXT")

        local closeBtn = Theme.CreateFlatButton(f, "X", 24, 22)
        closeBtn:SetPoint("TOPRIGHT", -8, -8)
        closeBtn:SetScript("OnClick", function() f:Hide() end)

        f._scope = "page"

        local btnPage = Theme.CreateFlatButton(f, L.EXPORT_SCOPE_PAGE or "Current Page", 110, 24)
        btnPage:SetPoint("TOPLEFT", 14, -38)
        f.btnPage = btnPage

        local btnAll = Theme.CreateFlatButton(f, L.EXPORT_SCOPE_ALL or "All Pages", 110, 24)
        btnAll:SetPoint("LEFT", btnPage, "RIGHT", 6, 0)
        f.btnAll = btnAll

        local fileLbl = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fileLbl:SetPoint("LEFT", btnAll, "RIGHT", 14, 0)
        fileLbl:SetText(L.EXPORT_FILENAME or "File:")

        local fileInput = Theme.CreateFlatEditBox(f, 120, 22, "note.txt")
        fileInput:SetPoint("LEFT", fileLbl, "RIGHT", 6, 0)
        fileInput:SetText("note.txt")
        f.fileInput = fileInput

        local hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        hint:SetPoint("TOPLEFT", 14, -68)
        hint:SetPoint("TOPRIGHT", -14, -68)
        hint:SetJustifyH("LEFT")
        hint:SetTextColor(Theme.Colors.textMuted[1], Theme.Colors.textMuted[2], Theme.Colors.textMuted[3], 1)
        hint:SetText(L.EXPORT_TXT_HINT or "")
        f.hintText = hint

        local scrollBg = CreateFrame("Frame", nil, f, "BackdropTemplate")
        scrollBg:SetPoint("TOPLEFT", 14, -102)
        scrollBg:SetPoint("BOTTOMRIGHT", -14, 48)
        Theme.ApplyBackdrop(scrollBg, Theme.Colors.bgInput, Theme.Colors.border)

        local scroll = CreateFrame("ScrollFrame", nil, scrollBg, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 6, -6)
        scroll:SetPoint("BOTTOMRIGHT", -26, 6)

        local editBox = CreateFrame("EditBox", nil, scroll)
        editBox:SetMultiLine(true)
        editBox:SetAutoFocus(false)
        editBox:SetFontObject("ChatFontSmall")
        editBox:SetWidth(530)
        editBox:SetScript("OnEscapePressed", function(selfBox) selfBox:ClearFocus() end)
        scroll:SetScrollChild(editBox)
        f.editBox = editBox

        local statusLbl = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        statusLbl:SetPoint("BOTTOMLEFT", 14, 42)
        statusLbl:SetTextColor(Theme.Colors.success[1], Theme.Colors.success[2], Theme.Colors.success[3], 1)
        f.statusLbl = statusLbl

        local copyBtn = Theme.CreateFlatButton(f, L.BTN_COPY_ALL or "Select All (Ctrl+C)", 145, 26, { bg = Theme.Colors.bgButtonAct })
        copyBtn:SetPoint("BOTTOMLEFT", 14, 12)
        copyBtn:SetScript("OnClick", function()
            f.editBox:SetFocus()
            f.editBox:HighlightText()
        end)

        local saveCacheBtn = Theme.CreateFlatButton(f, L.EXPORT_SAVE_CACHE or "Save note.txt Cache", 170, 26)
        saveCacheBtn:SetPoint("LEFT", copyBtn, "RIGHT", 8, 0)
        saveCacheBtn:SetScript("OnClick", function()
            local fname = ns.Trim(f.fileInput:GetText() or "")
            if fname == "" then fname = "note.txt" end
            local _, mode, outName = ns.Codec.ExportTxt(f._scope, fname)
            local scopeLabel = (f._scope == "all") and (L.EXPORT_SCOPE_ALL or "All") or (L.EXPORT_SCOPE_PAGE or "Page")
            if mode == "file_written" then
                f.statusLbl:SetText("Written: " .. tostring(outName))
            else
                f.statusLbl:SetText(string.format(L.EXPORT_SAVED_OK or "Saved (%s) -> %s", scopeLabel, tostring(outName)))
            end
        end)

        local closeBottom = Theme.CreateFlatButton(f, L.BTN_CLOSE or "Close", 80, 26)
        closeBottom:SetPoint("BOTTOMRIGHT", -14, 12)
        closeBottom:SetScript("OnClick", function() f:Hide() end)

        -- Regenerate and display the exported TXT preview for the selected scope.
        function f:RefreshContent()
            self.btnPage:SetActiveStyle(self._scope == "page")
            self.btnAll:SetActiveStyle(self._scope == "all")
            self.statusLbl:SetText("")
            local fname = ns.Trim(self.fileInput:GetText() or "")
            if fname == "" then fname = "note.txt" end
            local txt = ns.Codec.ExportTxt(self._scope, fname)
            self.editBox:SetText(txt or "")
            self.editBox:SetCursorPosition(0)
        end

        btnPage:SetScript("OnClick", function()
            f._scope = "page"
            f:RefreshContent()
        end)
        btnAll:SetScript("OnClick", function()
            f._scope = "all"
            f:RefreshContent()
        end)

        f:SetScript("OnHide", function()
            f.editBox:SetText("")
        end)

        self._exportTxtFrame = f
    end

    local f = self._exportTxtFrame
    if initialScope == "all" or initialScope == "page" then
        f._scope = initialScope
    end
    f:RefreshContent()
    f:Show()
    f.editBox:SetFocus()
    f.editBox:HighlightText()
end

--------------------------------------------------------------------------------
-- 8. Encrypted Share Export / Import Dialog
--------------------------------------------------------------------------------
-- Show the encrypted share export/import dialog with in-game zero-copy transfer buttons.
function Dialogs:ShowShareDialog(initialMode)
    local Theme = ns.Theme
    local L = ns.L or {}

    if not self._shareFrame then
        local f = CreateFrame("Frame", "WowNoteShareFrame", UIParent, "BackdropTemplate")
        f:SetSize(580, 405)
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        f:EnableMouse(true)
        f:SetMovable(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        Theme.ApplyBackdrop(f, Theme.Colors.bgMain, Theme.Colors.borderAccent)

        local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 14, -10)
        title:SetText(L.SHARE_TITLE or "Encrypted Share Export / Import")

        local closeBtn = Theme.CreateFlatButton(f, "X", 24, 22)
        closeBtn:SetPoint("TOPRIGHT", -8, -8)
        closeBtn:SetScript("OnClick", function() f:Hide() end)

        f._mode = "export"

        local tabExport = Theme.CreateFlatButton(f, L.SHARE_TAB_EXPORT or "Encrypt & Copy", 160, 24)
        tabExport:SetPoint("TOPLEFT", 14, -38)
        f.tabExport = tabExport

        local tabImport = Theme.CreateFlatButton(f, L.SHARE_TAB_IMPORT or "Decrypt & Insert", 160, 24)
        tabImport:SetPoint("LEFT", tabExport, "RIGHT", 6, 0)
        f.tabImport = tabImport

        local hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        hint:SetPoint("TOPLEFT", 14, -68)
        hint:SetPoint("TOPRIGHT", -14, -68)
        hint:SetJustifyH("LEFT")
        hint:SetTextColor(Theme.Colors.accent[1], Theme.Colors.accent[2], Theme.Colors.accent[3], 1)
        f.hint = hint

        local scrollBg = CreateFrame("Frame", nil, f, "BackdropTemplate")
        scrollBg:SetPoint("TOPLEFT", 14, -96)
        scrollBg:SetPoint("BOTTOMRIGHT", -14, 92)
        Theme.ApplyBackdrop(scrollBg, Theme.Colors.bgInput, Theme.Colors.border)

        local scroll = CreateFrame("ScrollFrame", nil, scrollBg, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 6, -6)
        scroll:SetPoint("BOTTOMRIGHT", -26, 6)

        -- Note: intentionally NOT registered with LinkHook so it preserves the
        -- note editor's lastFocusedEditBox & lastCursorPos for cursor insertion!
        local editBox = CreateFrame("EditBox", nil, scroll)
        editBox:SetMultiLine(true)
        editBox:SetAutoFocus(false)
        editBox:SetFontObject("ChatFontSmall")
        editBox:SetWidth(490)
        editBox:SetScript("OnEscapePressed", function(selfBox) selfBox:ClearFocus() end)
        scroll:SetScrollChild(editBox)
        f.editBox = editBox

        local errLbl = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        errLbl:SetPoint("BOTTOMLEFT", 14, 76)
        errLbl:SetTextColor(Theme.Colors.danger[1], Theme.Colors.danger[2], Theme.Colors.danger[3], 1)
        f.errLbl = errLbl

        -- In-Game Zero-Copy Send Bar (visible on Export tab)
        local sendBar = CreateFrame("Frame", nil, f)
        sendBar:SetHeight(28)
        sendBar:SetPoint("BOTTOMLEFT", 14, 42)
        sendBar:SetPoint("BOTTOMRIGHT", -14, 42)
        f.sendBar = sendBar

        local targetBox = Theme.CreateFlatEditBox(sendBar, 165, 24, L.SHARE_SEND_TARGET_PH or "Player name")
        targetBox:SetPoint("LEFT", 0, 0)
        f.targetBox = targetBox

        -- Encrypt and transmit the active page over the addon channel to a player or group.
        local function sendViaAddon(channel)
            if not ns.ShareTransport then return end
            local page = ns.NoteManager and ns.NoteManager:GetActivePage()
            local plain = ns.Codec.GetPagePlainContent(page)
            local title = page and page.title or ""
            local target = nil
            if channel == "WHISPER" then
                target = ns.Trim(targetBox:GetText() or "")
                if target == "" and ns.ContextProvider then
                    local tEnt = ns.ContextProvider:GetUnitEntity("target")
                    if tEnt and tEnt.kind == "player" then
                        target = tEnt.name
                    end
                end
                if not target or target == "" then
                    f.errLbl:SetTextColor(Theme.Colors.danger[1], Theme.Colors.danger[2], Theme.Colors.danger[3], 1)
                    f.errLbl:SetText(L.SHARE_SEND_NO_TARGET or "No target player")
                    return
                end
            end
            local ok, chunksOrErr = ns.ShareTransport:SendToPlayerOrChannel(channel, target, title, plain)
            if ok then
                f.errLbl:SetTextColor(Theme.Colors.success[1], Theme.Colors.success[2], Theme.Colors.success[3], 1)
                f.errLbl:SetText(string.format(L.SHARE_SENT_OK or "Sent to %s (%d)",
                    target or channel, tonumber(chunksOrErr) or 1))
            else
                f.errLbl:SetTextColor(Theme.Colors.danger[1], Theme.Colors.danger[2], Theme.Colors.danger[3], 1)
                f.errLbl:SetText("Send failed: " .. tostring(chunksOrErr))
            end
        end

        local btnWhisper = Theme.CreateFlatButton(sendBar, L.SHARE_SEND_WHISPER or "Whisper", 72, 24, { bg = Theme.Colors.bgButtonAct })
        btnWhisper:SetPoint("LEFT", targetBox, "RIGHT", 6, 0)
        btnWhisper:SetScript("OnClick", function() sendViaAddon("WHISPER") end)

        local btnParty = Theme.CreateFlatButton(sendBar, L.SHARE_SEND_PARTY or "Party", 58, 24)
        btnParty:SetPoint("LEFT", btnWhisper, "RIGHT", 4, 0)
        btnParty:SetScript("OnClick", function() sendViaAddon("PARTY") end)

        local btnRaid = Theme.CreateFlatButton(sendBar, L.SHARE_SEND_RAID or "Raid", 58, 24)
        btnRaid:SetPoint("LEFT", btnParty, "RIGHT", 4, 0)
        btnRaid:SetScript("OnClick", function() sendViaAddon("RAID") end)

        local btnGuild = Theme.CreateFlatButton(sendBar, L.SHARE_SEND_GUILD or "Guild", 58, 24)
        btnGuild:SetPoint("LEFT", btnRaid, "RIGHT", 4, 0)
        btnGuild:SetScript("OnClick", function() sendViaAddon("GUILD") end)

        local actionBtn = Theme.CreateFlatButton(f, L.BTN_COPY_ALL or "Select All (Ctrl+C)", 180, 26, { bg = Theme.Colors.bgButtonAct })
        actionBtn:SetPoint("BOTTOMLEFT", 14, 10)
        f.actionBtn = actionBtn

        local closeBottom = Theme.CreateFlatButton(f, L.BTN_CLOSE or "Close", 80, 26)
        closeBottom:SetPoint("BOTTOMRIGHT", -14, 10)
        closeBottom:SetScript("OnClick", function() f:Hide() end)

        -- Update the share dialog UI and content when switching between Export and Import tabs.
        function f:RefreshMode()
            self.tabExport:SetActiveStyle(self._mode == "export")
            self.tabImport:SetActiveStyle(self._mode == "import")
            self.errLbl:SetText("")

            if self._mode == "export" then
                self.sendBar:Show()
                self.hint:SetText(L.SHARE_EXPORT_HINT or "")
                self.actionBtn:SetButtonText(L.BTN_COPY_ALL or "Select All (Ctrl+C)")
                -- Auto-fill target box if currently targeting a player
                if ns.ContextProvider then
                    local tEnt = ns.ContextProvider:GetUnitEntity("target")
                    if tEnt and tEnt.kind == "player" and tEnt.name then
                        self.targetBox:SetText(tEnt.name)
                    end
                end
                local page = ns.NoteManager and ns.NoteManager:GetActivePage()
                local plain = ns.Codec.GetPagePlainContent(page)
                local encoded = ns.Codec.Encrypt(plain)
                self.editBox:SetText(encoded)
                self.editBox:SetCursorPosition(0)
                self.editBox:SetFocus()
                self.editBox:HighlightText()
                self.actionBtn:SetScript("OnClick", function()
                    self.editBox:SetFocus()
                    self.editBox:HighlightText()
                end)
            else
                self.sendBar:Hide()
                self.hint:SetText(L.SHARE_IMPORT_HINT or "")
                self.actionBtn:SetButtonText(L.SHARE_IMPORT_BTN or "Decrypt & Insert at Cursor")
                self.editBox:SetText("")
                self.editBox:SetFocus()
                self.actionBtn:SetScript("OnClick", function()
                    local raw = self.editBox:GetText() or ""
                    local plain, err = ns.Codec.Decrypt(raw)
                    if not plain then
                        if err == "empty" then
                            self.errLbl:SetText(L.SHARE_ERR_EMPTY or "Empty input")
                        elseif err == "invalid_format" then
                            self.errLbl:SetText(L.SHARE_ERR_FORMAT or "Invalid format")
                        else
                            self.errLbl:SetText(L.SHARE_ERR_CHECKSUM or "Decrypt failed")
                        end
                        return
                    end
                    self:Hide()
                    local inserted = false
                    if ns.LinkHook then
                        inserted = ns.LinkHook:InsertTextAtCursor(plain, true)
                    end
                    if not inserted and ns.InsertRawTextIntoNote then
                        inserted = ns:InsertRawTextIntoNote(plain, false)
                    end
                    if inserted and ns.EventBus then
                        ns.EventBus:Emit("STATUS_NOTICE",
                            string.format(L.SHARE_IMPORT_OK or "Inserted %d chars", #plain),
                            "success")
                    end
                end)
            end
        end

        tabExport:SetScript("OnClick", function()
            f._mode = "export"
            f:RefreshMode()
        end)
        tabImport:SetScript("OnClick", function()
            f._mode = "import"
            f:RefreshMode()
        end)

        f:SetScript("OnHide", function()
            f.editBox:SetText("")
            f.errLbl:SetText("")
        end)

        self._shareFrame = f
    end

    local f = self._shareFrame
    f._mode = (initialMode == "import") and "import" or "export"
    f:Show()
    f:RefreshMode()
end

--------------------------------------------------------------------------------
-- 9. Receive Shared Note Dialog (Clicked from Chat Hyperlink - Zero Copy!)
--------------------------------------------------------------------------------
-- Show the preview and one-click import dialog when a player clicks a shared note link in chat.
function Dialogs:ShowReceiveShareDialog(entry)
    if not entry then
        return
    end
    local Theme = ns.Theme
    local L = ns.L or {}

    if not self._receiveShareFrame then
        local f = CreateFrame("Frame", "WowNoteReceiveShareFrame", UIParent, "BackdropTemplate")
        f:SetSize(520, 340)
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        f:EnableMouse(true)
        f:SetMovable(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        Theme.ApplyBackdrop(f, Theme.Colors.bgMain, Theme.Colors.borderAccent)

        local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 14, -10)
        title:SetText(L.SHARE_RECV_TITLE or "Received Shared Note")

        local closeBtn = Theme.CreateFlatButton(f, "X", 24, 22)
        closeBtn:SetPoint("TOPRIGHT", -8, -8)
        closeBtn:SetScript("OnClick", function() f:Hide() end)

        local fromLbl = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fromLbl:SetPoint("TOPLEFT", 14, -36)
        fromLbl:SetTextColor(Theme.Colors.accent[1], Theme.Colors.accent[2], Theme.Colors.accent[3], 1)
        f.fromLbl = fromLbl

        local scrollBg = CreateFrame("Frame", nil, f, "BackdropTemplate")
        scrollBg:SetPoint("TOPLEFT", 14, -58)
        scrollBg:SetPoint("BOTTOMRIGHT", -14, 48)
        Theme.ApplyBackdrop(scrollBg, Theme.Colors.bgInput, Theme.Colors.border)

        local scroll = CreateFrame("ScrollFrame", nil, scrollBg, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 6, -6)
        scroll:SetPoint("BOTTOMRIGHT", -26, 6)

        local editBox = CreateFrame("EditBox", nil, scroll)
        editBox:SetMultiLine(true)
        editBox:SetAutoFocus(false)
        editBox:SetFontObject("ChatFontSmall")
        editBox:SetWidth(450)
        editBox:SetScript("OnEscapePressed", function(selfBox) selfBox:ClearFocus() end)
        scroll:SetScrollChild(editBox)
        f.editBox = editBox

        local btnInsert = Theme.CreateFlatButton(f, L.SHARE_RECV_INSERT or "Insert at Cursor", 140, 26, { bg = Theme.Colors.bgButtonAct })
        btnInsert:SetPoint("BOTTOMLEFT", 14, 12)
        f.btnInsert = btnInsert

        local btnNewPage = Theme.CreateFlatButton(f, L.SHARE_RECV_NEWPAGE or "Save as New Page", 140, 26)
        btnNewPage:SetPoint("LEFT", btnInsert, "RIGHT", 8, 0)
        f.btnNewPage = btnNewPage

        local btnClose = Theme.CreateFlatButton(f, L.BTN_CLOSE or "Close", 80, 26)
        btnClose:SetPoint("BOTTOMRIGHT", -14, 12)
        btnClose:SetScript("OnClick", function() f:Hide() end)

        f:SetScript("OnHide", function()
            f.editBox:SetText("")
            f._entry = nil
        end)

        self._receiveShareFrame = f
    end

    local f = self._receiveShareFrame
    f._entry = entry
    local titleInfo = (entry.title and entry.title ~= "") and ("  |  " .. entry.title) or ""
    f.fromLbl:SetText(string.format(L.SHARE_RECV_FROM or "From: %s", tostring(entry.sender or "Unknown")) .. titleInfo)
    f.editBox:SetText(entry.content or "")
    f.editBox:SetCursorPosition(0)

    f.btnInsert:SetScript("OnClick", function()
        local txt = entry.content or ""
        f:Hide()
        local inserted = false
        if ns.LinkHook then
            inserted = ns.LinkHook:InsertTextAtCursor(txt, true)
        end
        if not inserted and ns.InsertRawTextIntoNote then
            inserted = ns:InsertRawTextIntoNote(txt, true)
        end
        if inserted and ns.EventBus then
            ns.EventBus:Emit("STATUS_NOTICE",
                string.format(L.SHARE_IMPORT_OK or "Inserted %d chars", #txt), "success")
        end
    end)

    f.btnNewPage:SetScript("OnClick", function()
        local txt = entry.content or ""
        local pageTitle = (entry.title and entry.title ~= "") and entry.title
            or ((L.SHARE_LINK_PREFIX or "Shared") .. " - " .. tostring(entry.sender or ""))
        f:Hide()
        local page = ns.NoteManager:CreatePage({
            title = pageTitle,
            mode = "text",
            text = txt,
        })
        -- Auto-convert to checklist if content looks like a [x]/[ ] checklist
        if txt:find("^%[[xX ]%] ") or txt:find("\n%[[xX ]%] ") then
            ns.NoteManager:ConvertMode(page.id, "checklist")
        end
        ns.NoteManager:SetActivePage(page.id)
        if ns.MainFrame then
            ns.MainFrame:Create():Show()
            ns.MainFrame:LoadActivePage()
            ns.MainFrame:ShowStatusNotice(
                string.format(L.SHARE_RECV_SAVED_PAGE or "Saved: %s", page.title), "success")
        end
    end)

    f:Show()
end

ns.Dialogs = Dialogs
return Dialogs
