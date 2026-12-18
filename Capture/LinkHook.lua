local _, ns = ...
if type(ns) ~= "table" then
    ns = _G and _G.WowNote or {}
end

local LinkHook = {
    _initialized = false,
    _registeredBoxes = {},
    _lastFocusedEditBox = nil,
    _lastCursorPos = 0,
    _lastInsertTime = 0,
    _lastInsertedRaw = nil,
}

-- Install secure hooks on ChatEdit_InsertLink and HandleModifiedItemClick for Shift+Click capture.
function LinkHook:Init()
    if self._initialized then
        return
    end
    self._initialized = true

    if _G and type(_G.hooksecurefunc) == "function" then
        if type(_G.ChatEdit_InsertLink) == "function" then
            _G.hooksecurefunc("ChatEdit_InsertLink", function(link)
                ns.SafeCall("LinkHook:ChatEdit_InsertLink", self.OnLinkIntercepted, self, link, "ChatEdit_InsertLink")
            end)
        end
        if type(_G.HandleModifiedItemClick) == "function" then
            _G.hooksecurefunc("HandleModifiedItemClick", function(link)
                ns.SafeCall("LinkHook:HandleModifiedItemClick", self.OnLinkIntercepted, self, link, "HandleModifiedItemClick")
            end)
        end
        if ns.Logger then
            ns.Logger:Info("LinkHook", "Registered secure hooks for Shift+Click link capture")
        end
    else
        if ns.Logger then
            ns.Logger:Warn("LinkHook", "hooksecurefunc unavailable")
        end
    end
end

-- Register a wownote EditBox so focus and cursor position are tracked across clicks.
function LinkHook:RegisterEditBox(editBox, opts)
    if not editBox then
        return
    end
    self._registeredBoxes[editBox] = opts or { multiline = false }

    if editBox.HookScript then
        editBox:HookScript("OnEditFocusGained", function(box)
            self._lastFocusedEditBox = box
        end)
        editBox:HookScript("OnEditFocusLost", function(box)
            self._lastFocusedEditBox = box
            if box.GetCursorPosition then
                local ok, pos = pcall(box.GetCursorPosition, box)
                if ok and type(pos) == "number" then
                    self._lastCursorPos = pos
                end
            end
        end)
    end
end

-- Return whichever registered wownote EditBox currently holds keyboard focus, if any.
function LinkHook:GetActiveFocusedEditBox()
    for box in pairs(self._registeredBoxes) do
        if box.HasFocus and box:HasFocus() and (not box.IsVisible or box:IsVisible()) then
            return box
        end
    end
    return nil
end

-- Return the currently focused EditBox or fall back to the most recently focused visible EditBox.
function LinkHook:GetTargetEditBox()
    local focused = self:GetActiveFocusedEditBox()
    if focused then
        return focused, true
    end
    local last = self._lastFocusedEditBox
    if last and (not last.IsVisible or last:IsVisible()) then
        return last, false
    end
    return nil, false
end

-- Insert text at the tracked cursor position, restoring EditBox focus if requested.
function LinkHook:InsertTextAtCursor(text, preferFocusRestore)
    if not text or text == "" then
        return false, "empty"
    end

    -- Check page lock state
    local page = ns.NoteManager and ns.NoteManager:GetActivePage()
    if page and page.locked then
        if ns.EventBus then
            ns.EventBus:Emit("STATUS_NOTICE", (ns.L and ns.L.STATUS_READONLY) or "Locked", "warn")
        end
        return false, "locked"
    end

    local box, isCurrentlyFocused = self:GetTargetEditBox()
    if not box then
        return false, "no_editbox"
    end

    -- Restore focus & cursor position when clicking toolbar buttons caused focus loss
    if not isCurrentlyFocused and preferFocusRestore ~= false then
        if box.SetFocus then
            pcall(box.SetFocus, box)
        end
        if box.SetCursorPosition and self._lastCursorPos then
            pcall(box.SetCursorPosition, box, self._lastCursorPos)
        end
    end

    local currentText = (box.GetText and box:GetText()) or ""
    local maxLen = ns.MAX_TEXT_LENGTH or 16000
    if #currentText + #text > maxLen then
        if ns.EventBus then
            ns.EventBus:Emit("STATUS_NOTICE",
                string.format((ns.L and ns.L.STATUS_TEXT_LIMIT) or "Limit %d", maxLen), "warn")
        end
        return false, "limit_reached"
    end

    if box.Insert then
        box:Insert(text)
    elseif box.SetText then
        box:SetText(currentText .. text)
    end

    if box.GetCursorPosition then
        local ok, pos = pcall(box.GetCursorPosition, box)
        if ok and type(pos) == "number" then
            self._lastCursorPos = pos
        end
    end

    return true, nil
end

-- Intercept Shift+Clicked WoW hyperlinks when a wownote EditBox is focused and insert formatted text.
function LinkHook:OnLinkIntercepted(rawLink, source)
    if not rawLink or rawLink == "" then
        return
    end
    -- Only intercept when one of wownote's own edit boxes actually has focus!
    local focused = self:GetActiveFocusedEditBox()
    if not focused then
        return
    end

    local SG = ns.SecretGuard
    local link = SG and SG.SafeString(rawLink, nil, "LinkHook:" .. tostring(source)) or tostring(rawLink)
    if not link or link == "" then
        return
    end

    -- Deduplicate HandleModifiedItemClick + ChatEdit_InsertLink firing in the same frame
    local now = (_G.GetTime and _G.GetTime()) or os.clock()
    if self._lastInsertedRaw == link and (now - self._lastInsertTime) < 0.08 then
        return
    end
    self._lastInsertedRaw = link
    self._lastInsertTime = now

    local name = ns.ContextProvider and ns.ContextProvider:StripHyperlinkToName(link) or link
    local kind = "item"
    if link:find("|Hspell:", 1, true) then
        kind = "spell"
    elseif link:find("|Hquest:", 1, true) then
        kind = "quest"
    elseif link:find("|Hplayer:", 1, true) then
        kind = "player"
    end

    local entity = {
        kind = kind,
        name = name,
        link = link,
    }
    if ns.TooltipCapture then
        ns.TooltipCapture:RecordEntity(entity)
    end

    local formatted = ns.ContextProvider and ns.ContextProvider:FormatEntity(entity) or name
    local ok = self:InsertTextAtCursor(formatted .. " ", false)
    if ok and ns.Logger then
        ns.Logger:Debug("LinkHook", string.format("Inserted via %s: %s", tostring(source), formatted))
    end
end

ns.LinkHook = LinkHook
return LinkHook
