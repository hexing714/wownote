local _, ns = ...
if type(ns) ~= "table" then
    ns = _G and _G.WowNote or {}
end

local ChecklistEditor = {}

-- Create the pooled checklist editor with batch controls and persistent bottom add-item input.
function ChecklistEditor:Create(parent)
    local Theme = ns.Theme
    local L = ns.L or {}

    local container = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    Theme.ApplyBackdrop(container, Theme.Colors.bgInput, Theme.Colors.border)

    -- Top Checklist Controls Bar
    local topBar = CreateFrame("Frame", nil, container, "BackdropTemplate")
    topBar:SetHeight(28)
    topBar:SetPoint("TOPLEFT", 1, -1)
    topBar:SetPoint("TOPRIGHT", -1, -1)
    Theme.ApplyBackdrop(topBar, Theme.Colors.bgToolbar, Theme.Colors.border)

    local btnUncheck = Theme.CreateFlatButton(topBar, L.UNCHECK_ALL or "Uncheck All", 92, 20)
    btnUncheck:SetPoint("LEFT", 6, 0)
    btnUncheck:SetScript("OnClick", function()
        if container._page then
            ns.NoteManager:UncheckAllItems(container._page.id)
        end
    end)

    local btnHideDone = Theme.CreateFlatButton(topBar, L.HIDE_COMPLETED or "Hide Done", 82, 20)
    btnHideDone:SetPoint("LEFT", btnUncheck, "RIGHT", 6, 0)
    btnHideDone:SetScript("OnClick", function()
        local cur = ns.Storage:GetSetting("hideCompleted")
        ns.Storage:SetSetting("hideCompleted", not cur)
        container:Refresh()
    end)
    container.btnHideDone = btnHideDone

    local btnDoneBottom = Theme.CreateFlatButton(topBar, L.COMPLETED_BOTTOM or "Done Bottom", 86, 20)
    btnDoneBottom:SetPoint("LEFT", btnHideDone, "RIGHT", 6, 0)
    btnDoneBottom:SetScript("OnClick", function()
        local cur = ns.Storage:GetSetting("completedAtBottom")
        ns.Storage:SetSetting("completedAtBottom", not cur)
        container:Refresh()
    end)
    container.btnDoneBottom = btnDoneBottom

    local btnClearDone = Theme.CreateFlatButton(topBar, L.CLEAR_COMPLETED or "Clear Done", 82, 20)
    btnClearDone:SetPoint("LEFT", btnDoneBottom, "RIGHT", 6, 0)
    btnClearDone:SetScript("OnClick", function()
        if container._page then
            ns.NoteManager:ClearCompletedItems(container._page.id)
        end
    end)

    -- Scrollable Items List
    local scroll = CreateFrame("ScrollFrame", nil, container, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 6, -34)
    scroll:SetPoint("BOTTOMRIGHT", -26, 38)
    container.scroll = scroll

    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(460, 200)
    scroll:SetScrollChild(content)
    container.content = content

    -- Persistent Bottom "Add Item" Bar
    local addBar = CreateFrame("Frame", nil, container, "BackdropTemplate")
    addBar:SetHeight(32)
    addBar:SetPoint("BOTTOMLEFT", 1, 1)
    addBar:SetPoint("BOTTOMRIGHT", -1, 1)
    Theme.ApplyBackdrop(addBar, Theme.Colors.bgToolbar, Theme.Colors.border)

    local addInput = Theme.CreateFlatEditBox(addBar, 380, 24, L.ADD_ITEM_PLACEHOLDER or "Add item (Enter)...")
    addInput:SetPoint("LEFT", 6, 0)
    addInput:SetPoint("RIGHT", -60, 0)
    container.addInput = addInput

    if ns.LinkHook then
        ns.LinkHook:RegisterEditBox(addInput, { multiline = false })
    end
    addInput:HookScript("OnMouseDown", function(selfBox)
        if ns.MainFrame and ns.MainFrame.frame and ns.MainFrame.frame.Raise then
            ns.MainFrame.frame:Raise()
        end
        if _G.GetCurrentKeyBoardFocus then
            local cur = _G.GetCurrentKeyBoardFocus()
            if cur and cur ~= selfBox and cur.ClearFocus then
                pcall(cur.ClearFocus, cur)
            end
        end
        if container._page and not container._page.locked then
            selfBox:SetFocus()
        end
    end)

    -- Append the text from the bottom input box as a new checklist item and retain focus.
    local function submitNewItem()
        if not container._page then
            return
        end
        if container._page.locked then
            if ns.EventBus then
                ns.EventBus:Emit("STATUS_NOTICE", L.STATUS_READONLY or "Locked", "warn")
            end
            return
        end
        local txt = ns.Trim(addInput:GetText() or "")
        if txt == "" then
            return
        end
        local item, err = ns.NoteManager:AddChecklistItem(container._page.id, txt, false)
        if err == "limit_reached" then
            if ns.EventBus then
                ns.EventBus:Emit("STATUS_NOTICE",
                    string.format(L.STATUS_ITEM_LIMIT or "Limit %d", ns.MAX_CHECKLIST_ITEMS or 200), "warn")
            end
            return
        end
        addInput:SetText("")
        addInput:SetFocus()
    end

    addInput:SetScript("OnEnterPressed", submitNewItem)

    local addBtn = Theme.CreateFlatButton(addBar, "+", 46, 24, { bg = Theme.Colors.bgButtonAct })
    addBtn:SetPoint("RIGHT", -6, 0)
    addBtn:SetScript("OnClick", submitNewItem)

    -- Pooled Checklist Rows
    container._pool = ns.CreateFramePool(function()
        local row = CreateFrame("Frame", nil, content, "BackdropTemplate")
        row:SetHeight(28)
        Theme.ApplyBackdrop(row, Theme.Colors.bgItem, Theme.Colors.border)

        local cb = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
        cb:SetSize(22, 22)
        cb:SetPoint("LEFT", 4, 0)
        row.cb = cb

        local delBtn = Theme.CreateFlatButton(row, L.ITEM_DELETE or "X", 24, 20, { textColor = Theme.Colors.danger })
        delBtn:SetPoint("RIGHT", -4, 0)
        row.delBtn = delBtn

        local downBtn = Theme.CreateFlatButton(row, L.ITEM_DOWN or "v", 22, 20)
        downBtn:SetPoint("RIGHT", delBtn, "LEFT", -3, 0)
        row.downBtn = downBtn

        local upBtn = Theme.CreateFlatButton(row, L.ITEM_UP or "^", 22, 20)
        upBtn:SetPoint("RIGHT", downBtn, "LEFT", -3, 0)
        row.upBtn = upBtn

        local edit = CreateFrame("EditBox", nil, row)
        edit:SetAutoFocus(false)
        edit:SetFontObject("ChatFontNormal")
        edit:SetPoint("LEFT", cb, "RIGHT", 4, 0)
        edit:SetPoint("RIGHT", upBtn, "LEFT", -6, 0)
        edit:SetHeight(22)
        edit:SetScript("OnEscapePressed", function(selfBox) selfBox:ClearFocus() end)
        row.edit = edit

        if ns.LinkHook then
            ns.LinkHook:RegisterEditBox(edit, { multiline = false })
        end
        edit:HookScript("OnMouseDown", function(selfBox)
            if ns.MainFrame and ns.MainFrame.frame and ns.MainFrame.frame.Raise then
                ns.MainFrame.frame:Raise()
            end
            if _G.GetCurrentKeyBoardFocus then
                local cur = _G.GetCurrentKeyBoardFocus()
                if cur and cur ~= selfBox and cur.ClearFocus then
                    pcall(cur.ClearFocus, cur)
                end
            end
            if container._page and not container._page.locked then
                selfBox:SetFocus()
            end
        end)

        -- Bind scripts once per pooled row to avoid closure allocation on Refresh()
        cb:SetScript("OnClick", function(selfCb)
            if row._pageId and row._item then
                ns.NoteManager:UpdateChecklistItem(row._pageId, row._item.id, nil, selfCb:GetChecked())
            end
        end)
        -- Persist inline edits made to a checklist row's text field.
        local function commitRowEdit(selfBox)
            if row._pageId and row._item then
                local newTxt = selfBox:GetText() or ""
                if newTxt ~= row._item.text then
                    ns.NoteManager:UpdateChecklistItem(row._pageId, row._item.id, newTxt, nil)
                end
            end
        end
        edit:SetScript("OnEditFocusLost", commitRowEdit)
        edit:SetScript("OnEnterPressed", function(selfBox)
            commitRowEdit(selfBox)
            selfBox:ClearFocus()
        end)
        upBtn:SetScript("OnClick", function()
            if row._pageId and row._item then
                ns.NoteManager:MoveChecklistItem(row._pageId, row._item.id, "up")
            end
        end)
        downBtn:SetScript("OnClick", function()
            if row._pageId and row._item then
                ns.NoteManager:MoveChecklistItem(row._pageId, row._item.id, "down")
            end
        end)
        delBtn:SetScript("OnClick", function()
            if row._pageId and row._item then
                ns.NoteManager:DeleteChecklistItem(row._pageId, row._item.id)
            end
        end)

        return row
    end, function(row)
        row._pageId = nil
        row._item = nil
        row._itemId = nil
    end)

    container:SetScript("OnSizeChanged", function(_, w)
        if w and w > 60 then
            content:SetWidth(w - 36)
            container:Refresh()
        end
    end)

    -- Bind a checklist page to the editor and refresh its rows.
    function container:LoadPage(page)
        self._page = page
        self:Refresh()
    end

    -- Render all visible checklist items into pooled row frames according to filter/sort settings.
    function container:Refresh()
        self._pool:ReleaseAll()
        local hideDone = ns.Storage and ns.Storage:GetSetting("hideCompleted") or false
        local doneBottom = ns.Storage and ns.Storage:GetSetting("completedAtBottom") or false
        self.btnHideDone:SetActiveStyle(hideDone)
        self.btnDoneBottom:SetActiveStyle(doneBottom)

        local page = self._page
        if not page then
            return
        end

        local locked = not not page.locked
        self.addInput:EnableMouse(not locked)

        local items = ns.NoteManager:GetVisibleChecklistItems(page)
        local rowWidth = math.max(200, self.content:GetWidth() or 460)
        local y = -2

        for i = 1, #items do
            local it = items[i]
            local row = self._pool:Acquire()
            row._pageId = page.id
            row._item = it
            row._itemId = it.id
            row:SetWidth(rowWidth)
            row:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, y)

            row.cb:SetChecked(not not it.checked)
            row.cb:SetEnabled(not locked)
            row.edit:SetText(it.text or "")
            row.edit:EnableMouse(not locked)

            if it.checked then
                row.edit:SetTextColor(Theme.Colors.textDone[1], Theme.Colors.textDone[2], Theme.Colors.textDone[3], 1)
            else
                row.edit:SetTextColor(Theme.Colors.textPrimary[1], Theme.Colors.textPrimary[2], Theme.Colors.textPrimary[3], 1)
            end

            y = y - 31
        end

        self.content:SetHeight(math.max(40, math.abs(y) + 8))
    end

    -- Return the default EditBox (bottom add-item input) for quick insertion.
    function container:GetDefaultEditBox()
        return self.addInput
    end

    return container
end

ns.ChecklistEditor = ChecklistEditor
return ChecklistEditor
