local _, ns = ...
if type(ns) ~= "table" then
    ns = _G and _G.WowNote or {}
end

local MapCapture = {
    _hooked = false,
    _mapButton = nil,
}

--------------------------------------------------------------------------------
-- User Waypoint (C_Map.GetUserWaypoint)
--------------------------------------------------------------------------------
-- Read the player's active World Map user waypoint and format its coordinates and hyperlink.
function MapCapture:GetUserWaypoint()
    local SG = ns.SecretGuard
    if not (_G.C_Map and _G.C_Map.HasUserWaypoint and _G.C_Map.GetUserWaypoint) then
        return nil, "api_unavailable"
    end

    local okHas, hasWp = SG.SafeCall("C_Map.HasUserWaypoint", _G.C_Map.HasUserWaypoint)
    if not okHas or not hasWp then
        return nil, "no_waypoint"
    end

    local okWp, wp = SG.SafeCall("C_Map.GetUserWaypoint", _G.C_Map.GetUserWaypoint)
    if not okWp or type(wp) ~= "table" then
        return nil, "no_waypoint"
    end

    local mapID = SG.SafeNumber(wp.uiMapID, nil, "UserWaypoint.uiMapID")
    local xPct, yPct = nil, nil
    if wp.position and type(wp.position.GetXY) == "function" then
        local okXY, px, py = SG.SafeCall("UserWaypoint:GetXY", wp.position.GetXY, wp.position)
        if okXY and type(px) == "number" and type(py) == "number" then
            xPct = px * 100
            yPct = py * 100
        end
    end

    if not mapID or not xPct or not yPct then
        return nil, "invalid_waypoint"
    end

    local mapName = "Map#" .. tostring(mapID)
    if _G.C_Map.GetMapInfo then
        local okInfo, info = SG.SafeCall("C_Map.GetMapInfo", _G.C_Map.GetMapInfo, mapID)
        if okInfo and type(info) == "table" and info.name then
            mapName = SG.SafeString(info.name, mapName, "MapInfo.name")
        end
    end

    local link = nil
    if _G.C_Map.GetUserWaypointHyperlink then
        local okL, wpLink = SG.SafeCall("C_Map.GetUserWaypointHyperlink", _G.C_Map.GetUserWaypointHyperlink)
        if okL then
            link = SG.SafeString(wpLink, nil, "UserWaypointHyperlink")
        end
    end
    if not link then
        link = string.format("|cffffff00|Hworldmap:%d:%d:%d|h[%s %.1f, %.1f]|h|r",
            mapID, math.floor(xPct * 100), math.floor(yPct * 100), mapName, xPct, yPct)
    end

    return {
        kind = "waypoint",
        name = mapName,
        mapID = mapID,
        x = xPct,
        y = yPct,
        display = string.format("%s (%.1f, %.1f)", mapName, xPct, yPct),
        link = link,
    }, nil
end

--------------------------------------------------------------------------------
-- World Map Cursor Coordinate Extraction
--------------------------------------------------------------------------------
-- Extract the normalized cursor position on the open WorldMapFrame as map coordinates.
function MapCapture:GetWorldMapCursorCoords()
    local SG = ns.SecretGuard
    local wmf = _G and _G.WorldMapFrame
    if not wmf or not wmf.IsShown or not wmf:IsShown() then
        return nil, "map_closed"
    end

    local mapID = wmf.GetMapID and wmf:GetMapID()
    if not mapID then
        return nil, "no_map_id"
    end

    local sc = wmf.ScrollContainer
    if not sc or not sc.GetNormalizedCursorPosition then
        return nil, "no_scroll_container"
    end

    local okXY, nx, ny = SG.SafeCall("WorldMap.GetNormalizedCursorPosition", sc.GetNormalizedCursorPosition, sc)
    if not okXY or type(nx) ~= "number" or type(ny) ~= "number" then
        return nil, "invalid_cursor"
    end
    if nx < 0 or nx > 1 or ny < 0 or ny > 1 then
        return nil, "out_of_bounds"
    end

    local xPct, yPct = nx * 100, ny * 100
    local mapName = "Map#" .. tostring(mapID)
    if _G.C_Map and _G.C_Map.GetMapInfo then
        local okInfo, info = SG.SafeCall("C_Map.GetMapInfo", _G.C_Map.GetMapInfo, mapID)
        if okInfo and type(info) == "table" and info.name then
            mapName = SG.SafeString(info.name, mapName, "MapInfo.name")
        end
    end

    local link = string.format("|cffffff00|Hworldmap:%d:%d:%d|h[%s %.1f, %.1f]|h|r",
        mapID, math.floor(xPct * 100), math.floor(yPct * 100), mapName, xPct, yPct)

    return {
        kind = "location",
        name = mapName,
        mapID = mapID,
        x = xPct,
        y = yPct,
        display = string.format("%s (%.1f, %.1f)", mapName, xPct, yPct),
        link = link,
    }, nil
end

--------------------------------------------------------------------------------
-- Zero-Taint WorldMap Integration (Ctrl+Shift+Click & Toolbar Button)
--------------------------------------------------------------------------------
-- Attach secure Ctrl+Shift+Click coordinate capture and a toolbar button to WorldMapFrame.
function MapCapture:Init()
    if self._hooked then
        return
    end
    local wmf = _G and _G.WorldMapFrame
    if not wmf then
        if ns.Logger then
            ns.Logger:Debug("MapCapture", "WorldMapFrame not present; skipping map hook")
        end
        return
    end

    self._hooked = true

    -- Hook ScrollContainer (NOT canvas!) via HookScript so we never enable mouse
    -- on the passive canvas child frame, preserving right-click map zoom-out.
    local sc = wmf.ScrollContainer
    if sc and sc.HookScript and sc.GetScript and sc:GetScript("OnMouseUp") then
        pcall(function()
            sc:HookScript("OnMouseUp", function(_, button)
                if button == "LeftButton" and _G.IsControlKeyDown and _G.IsShiftKeyDown
                    and _G.IsControlKeyDown() and _G.IsShiftKeyDown() then
                    ns.SafeCall("MapCapture:CtrlShiftClick", function()
                        local ent = self:GetWorldMapCursorCoords()
                        if ent and ns.InsertEntityIntoNote then
                            ns:InsertEntityIntoNote(ent, true)
                        end
                    end)
                end
            end)
        end)
    end

    -- Add subtle button on WorldMapFrame to insert current waypoint or player pos
    if _G.CreateFrame and wmf.BorderFrame then
        local ok, btn = pcall(_G.CreateFrame, "Button", "WowNoteWorldMapBtn", wmf.BorderFrame, "UIPanelButtonTemplate")
        if ok and btn then
            btn:SetSize(86, 20)
            btn:SetPoint("TOPRIGHT", wmf.BorderFrame, "TOPRIGHT", -36, -2)
            btn:SetText("wownote")
            btn:SetScript("OnClick", function()
                ns.SafeCall("MapCapture:MapButton", function()
                    local ent = self:GetUserWaypoint()
                    if not ent and ns.ContextProvider then
                        ent = ns.ContextProvider:GetCurrentLocation()
                    end
                    if ent and ns.InsertEntityIntoNote then
                        ns:InsertEntityIntoNote(ent, true)
                    end
                end)
            end)
            btn:SetScript("OnEnter", function(selfBtn)
                if _G.GameTooltip then
                    _G.GameTooltip:SetOwner(selfBtn, "ANCHOR_BOTTOMLEFT")
                    _G.GameTooltip:AddLine("wownote", 0.31, 0.76, 0.97)
                    _G.GameTooltip:AddLine("点击插入地图图钉或当前位置", 1, 1, 1)
                    _G.GameTooltip:AddLine("在地图上 Ctrl+Shift+点击 可插入鼠标坐标", 0.75, 0.75, 0.75)
                    _G.GameTooltip:Show()
                end
            end)
            btn:SetScript("OnLeave", function()
                if _G.GameTooltip then
                    _G.GameTooltip:Hide()
                end
            end)
            self._mapButton = btn
        end
    end

    if ns.Logger then
        ns.Logger:Info("MapCapture", "WorldMap hooks initialized")
    end
end

ns.MapCapture = MapCapture
return MapCapture
