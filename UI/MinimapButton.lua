local _, ns = ...
if type(ns) ~= "table" then
    ns = _G and _G.WowNote or {}
end

local MinimapButton = {
    button = nil,
}

-- Position the minimap button along the minimap circumference at the given angle in degrees.
local function updatePosition(btn, angleDeg)
    local rad = math.rad(angleDeg or 225)
    local radius = 80
    local x = math.cos(rad) * radius
    local y = math.sin(rad) * radius
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", _G.Minimap, "CENTER", x, y)
end

-- Create and configure the draggable minimap toggle and diagnostics shortcut button.
function MinimapButton:Init()
    if self.button or not (_G.Minimap and _G.CreateFrame) then
        return
    end
    local L = ns.L or {}
    local state = ns.Storage and ns.Storage:GetMinimapState() or { angle = 225, hidden = false }

    local btn = CreateFrame("Button", "WowNoteMinimapButton", _G.Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")

    local overlay = btn:CreateTexture(nil, "OVERLAY")
    overlay:SetSize(53, 53)
    overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    overlay:SetPoint("TOPLEFT")

    local icon = btn:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(20, 20)
    icon:SetTexture("Interface\\Icons\\INV_Misc_Note_01")
    icon:SetPoint("CENTER", 0, 1)
    btn.icon = icon

    updatePosition(btn, state.angle)

    btn:SetScript("OnClick", function(_, mouseButton)
        ns.SafeCall("MinimapButton:OnClick", function()
            if mouseButton == "RightButton" then
                ns:OpenDiagWindow()
            else
                ns:ToggleMainFrame()
            end
        end)
    end)

    btn:SetScript("OnDragStart", function(selfBtn)
        selfBtn:SetScript("OnUpdate", function()
            local mx, my = _G.Minimap:GetCenter()
            local cx, cy = _G.GetCursorPosition()
            local scale = _G.Minimap:GetEffectiveScale() or 1
            cx, cy = cx / scale, cy / scale
            local deg = math.deg(math.atan2(cy - my, cx - mx))
            state.angle = deg
            updatePosition(selfBtn, deg)
        end)
    end)

    btn:SetScript("OnDragStop", function(selfBtn)
        selfBtn:SetScript("OnUpdate", nil)
    end)

    btn:SetScript("OnEnter", function(selfBtn)
        if _G.GameTooltip then
            _G.GameTooltip:SetOwner(selfBtn, "ANCHOR_LEFT")
            _G.GameTooltip:AddLine(L.MINIMAP_TITLE or "wownote", 0.31, 0.76, 0.97)
            _G.GameTooltip:AddLine(L.MINIMAP_LEFT or "Left-Click: Toggle", 1, 1, 1)
            _G.GameTooltip:AddLine(L.MINIMAP_RIGHT or "Right-Click: Diagnostics", 0.85, 0.85, 0.85)
            _G.GameTooltip:AddLine(L.MINIMAP_DRAG or "Drag: Move", 0.65, 0.65, 0.65)
            _G.GameTooltip:Show()
        end
    end)

    btn:SetScript("OnLeave", function()
        if _G.GameTooltip then
            _G.GameTooltip:Hide()
        end
    end)

    if state.hidden then
        btn:Hide()
    end

    self.button = btn
end

ns.MinimapButton = MinimapButton
return MinimapButton
