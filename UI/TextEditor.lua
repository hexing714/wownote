local _, ns = ...
if type(ns) ~= "table" then
    ns = _G and _G.WowNote or {}
end

local TextEditor = {}

-- Create the multi-line scrollable text editor container with debounced persistence.
function TextEditor:Create(parent)
    local Theme = ns.Theme

    local container = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    Theme.ApplyBackdrop(container, Theme.Colors.bgInput, Theme.Colors.border)

    local scroll = CreateFrame("ScrollFrame", nil, container, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -8)
    scroll:SetPoint("BOTTOMRIGHT", -28, 8)
    container.scroll = scroll

    local editBox = CreateFrame("EditBox", nil, scroll)
    editBox:SetMultiLine(true)
    editBox:SetAutoFocus(false)
    editBox:SetFontObject("ChatFontNormal")
    editBox:SetMaxLetters(ns.MAX_TEXT_LENGTH or 16000)
    editBox:SetWidth(460)
    editBox:SetHeight(300)
    editBox:SetScript("OnEscapePressed", function(selfBox)
        selfBox:ClearFocus()
    end)
    scroll:SetScrollChild(editBox)
    container.editBox = editBox

    -- Raise the main window, clear any foreign keyboard focus, and focus the text EditBox.
    local function focusEditorSafely()
        if ns.MainFrame and ns.MainFrame.frame and ns.MainFrame.frame.Raise then
            ns.MainFrame.frame:Raise()
        end
        if container._page and container._page.locked then
            return
        end
        -- Clear any stale keyboard focus held by another window (e.g. Bag search box)
        if _G.GetCurrentKeyBoardFocus then
            local cur = _G.GetCurrentKeyBoardFocus()
            if cur and cur ~= editBox and cur.ClearFocus then
                pcall(cur.ClearFocus, cur)
            end
        end
        if editBox.EnableKeyboard then
            editBox:EnableKeyboard(true)
        end
        editBox:EnableMouse(true)
        editBox:SetFocus()
    end

    -- Clicking anywhere in the editor container or scroll area focuses EditBox
    container:EnableMouse(true)
    container:SetScript("OnMouseUp", focusEditorSafely)
    scroll:EnableMouse(true)
    scroll:SetScript("OnMouseUp", focusEditorSafely)
    editBox:HookScript("OnMouseDown", focusEditorSafely)

    container:SetScript("OnSizeChanged", function(_, w, h)
        if w and w > 60 then
            editBox:SetWidth(w - 40)
        end
        if h and h > 40 then
            editBox:SetHeight(math.max(h - 20, 200))
        end
    end)

    -- Register with LinkHook for Shift+Click & QuickInsert cursor restoration
    if ns.LinkHook then
        ns.LinkHook:RegisterEditBox(editBox, { multiline = true })
    end

    container._suppressChange = false
    container._page = nil

    -- 500ms debounced sync + undo snapshot
    local debouncedSave = ns.Debounce(0.50, function(pageId, text)
        if not ns.NoteManager then
            return
        end
        local ok, status = ns.NoteManager:UpdateText(pageId, text, true)
        if status == "limit_reached" and ns.EventBus then
            ns.EventBus:Emit("STATUS_NOTICE",
                string.format((ns.L and ns.L.STATUS_TEXT_LIMIT) or "Limit %d", ns.MAX_TEXT_LENGTH or 16000),
                "warn")
        end
    end)

    editBox:SetScript("OnTextChanged", function(selfBox, isUserInput)
        if container._suppressChange or not container._page then
            return
        end
        if container._page.locked then
            container._suppressChange = true
            selfBox:SetText(container._page.text or "")
            container._suppressChange = false
            return
        end
        local txt = selfBox:GetText() or ""
        -- Update in-memory text immediately for responsive status bar; debounce Undo snapshot
        container._page.text = txt
        if isUserInput or txt ~= container._lastSyncedText then
            container._lastSyncedText = txt
            debouncedSave(container._page.id, txt)
        end
        if ns.EventBus then
            ns.EventBus:Emit("EDITOR_TEXT_TYPING", container._page)
        end
    end)

    -- Load a page's text content and lock state into the text editor.
    function container:LoadPage(page)
        self._page = page
        self._suppressChange = true
        local txt = (page and page.text) or ""
        self._lastSyncedText = txt
        self.editBox:SetText(txt)
        self.editBox:SetCursorPosition(0)
        if page and page.locked then
            self.editBox:EnableMouse(false)
            if self.editBox.EnableKeyboard then
                self.editBox:EnableKeyboard(false)
            end
            self.editBox:ClearFocus()
        else
            self.editBox:EnableMouse(true)
            if self.editBox.EnableKeyboard then
                self.editBox:EnableKeyboard(true)
            end
        end
        self._suppressChange = false
    end

    -- Return the underlying multi-line EditBox widget.
    function container:GetEditBox()
        return self.editBox
    end

    return container
end

ns.TextEditor = TextEditor
return TextEditor
