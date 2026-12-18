local _, ns = ...
if type(ns) ~= "table" then
    ns = _G and _G.WowNote or {}
end

local Theme = {
    Colors = {
        bgMain       = { 0.09, 0.10, 0.12, 0.96 },
        bgSidebar    = { 0.07, 0.08, 0.10, 0.98 },
        bgToolbar    = { 0.12, 0.14, 0.17, 1.00 },
        bgInput      = { 0.05, 0.06, 0.08, 1.00 },
        bgButton     = { 0.15, 0.17, 0.21, 1.00 },
        bgButtonHov  = { 0.21, 0.24, 0.30, 1.00 },
        bgButtonAct  = { 0.16, 0.32, 0.46, 1.00 },
        bgItem       = { 0.11, 0.12, 0.15, 0.90 },
        bgItemHover  = { 0.16, 0.18, 0.23, 1.00 },
        bgItemActive = { 0.14, 0.26, 0.38, 1.00 },
        border       = { 0.22, 0.25, 0.31, 1.00 },
        borderAccent = { 0.31, 0.76, 0.97, 0.90 },
        accent       = { 0.31, 0.76, 0.97, 1.00 },
        textPrimary  = { 0.92, 0.94, 0.96, 1.00 },
        textMuted    = { 0.58, 0.63, 0.70, 1.00 },
        textDone     = { 0.48, 0.52, 0.58, 1.00 },
        danger       = { 0.88, 0.30, 0.30, 1.00 },
        warn         = { 0.95, 0.72, 0.25, 1.00 },
        success      = { 0.45, 0.82, 0.55, 1.00 },
    },
    BackdropFlat = {
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    },
}

-- Apply the flat 1px dark backdrop and border colors to a frame.
function Theme.ApplyBackdrop(frame, bgColor, borderColor)
    if not frame or not frame.SetBackdrop then
        return
    end
    frame:SetBackdrop(Theme.BackdropFlat)
    local bg = bgColor or Theme.Colors.bgMain
    local bd = borderColor or Theme.Colors.border
    frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
    frame:SetBackdropBorderColor(bd[1], bd[2], bd[3], bd[4] or 1)
end

-- Create a styled flat button with hover, active-state, and optional tooltip support.
function Theme.CreateFlatButton(parent, text, width, height, opts)
    opts = opts or {}
    local btn = CreateFrame("Button", opts.name, parent, "BackdropTemplate")
    btn:SetSize(width or 80, height or 24)
    Theme.ApplyBackdrop(btn, opts.bg or Theme.Colors.bgButton, opts.border or Theme.Colors.border)

    local label = btn:CreateFontString(nil, "OVERLAY", opts.font or "GameFontHighlightSmall")
    label:SetPoint("CENTER", 0, 0)
    label:SetText(text or "")
    local tc = opts.textColor or Theme.Colors.textPrimary
    label:SetTextColor(tc[1], tc[2], tc[3], tc[4] or 1)
    btn.label = label
    btn._active = false
    btn._normalBg = opts.bg or Theme.Colors.bgButton

    -- Toggle the button's highlighted active visual style.
    function btn:SetActiveStyle(active)
        self._active = not not active
        local bg = self._active and Theme.Colors.bgButtonAct or self._normalBg
        local bd = self._active and Theme.Colors.borderAccent or Theme.Colors.border
        self:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
        self:SetBackdropBorderColor(bd[1], bd[2], bd[3], bd[4] or 1)
    end

    -- Update the button's centered label text.
    function btn:SetButtonText(t)
        self.label:SetText(t or "")
    end

    btn:SetScript("OnEnter", function(selfBtn)
        local bg = selfBtn._active and Theme.Colors.bgButtonAct or Theme.Colors.bgButtonHov
        selfBtn:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
        if selfBtn._tooltip and _G.GameTooltip then
            _G.GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
            _G.GameTooltip:SetText(selfBtn._tooltip, 1, 1, 1, true)
            _G.GameTooltip:Show()
        end
    end)

    btn:SetScript("OnLeave", function(selfBtn)
        local bg = selfBtn._active and Theme.Colors.bgButtonAct or selfBtn._normalBg
        selfBtn:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
        if _G.GameTooltip then
            _G.GameTooltip:Hide()
        end
    end)

    return btn
end

-- Create a styled single-line flat EditBox with placeholder text and focus border highlighting.
function Theme.CreateFlatEditBox(parent, width, height, placeholder)
    local box = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
    box:SetSize(width or 180, height or 24)
    box:SetAutoFocus(false)
    box:SetFontObject("ChatFontNormal")
    box:SetTextInsets(6, 6, 3, 3)
    Theme.ApplyBackdrop(box, Theme.Colors.bgInput, Theme.Colors.border)

    local ph = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    ph:SetPoint("LEFT", box, "LEFT", 7, 0)
    ph:SetText(placeholder or "")
    ph:SetTextColor(Theme.Colors.textMuted[1], Theme.Colors.textMuted[2], Theme.Colors.textMuted[3], 0.8)
    box.placeholder = ph

    -- Show or hide the placeholder overlay based on whether the EditBox is empty.
    local function updatePlaceholder(selfBox)
        local txt = selfBox:GetText() or ""
        if txt == "" then
            selfBox.placeholder:Show()
        else
            selfBox.placeholder:Hide()
        end
    end

    box:HookScript("OnTextChanged", updatePlaceholder)
    box:HookScript("OnEditFocusGained", function(selfBox)
        selfBox:SetBackdropBorderColor(
            Theme.Colors.borderAccent[1],
            Theme.Colors.borderAccent[2],
            Theme.Colors.borderAccent[3],
            1
        )
    end)
    box:HookScript("OnEditFocusLost", function(selfBox)
        selfBox:SetBackdropBorderColor(
            Theme.Colors.border[1],
            Theme.Colors.border[2],
            Theme.Colors.border[3],
            1
        )
        updatePlaceholder(selfBox)
    end)
    box:SetScript("OnEscapePressed", function(selfBox)
        selfBox:ClearFocus()
    end)

    return box
end

ns.Theme = Theme
return Theme
