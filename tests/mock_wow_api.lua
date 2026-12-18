-- Offline World of Warcraft: Forever 1.60.1 (Interface 16001) API Mock
-- Includes Secret Value injection, TooltipDataProcessor, hooksecurefunc, and UI frame stubs

local MockWoW = {
    _inCombat = false,
    _secretSet = {},
    _tooltipCallbacks = {},
    _secureHooks = {},
    _units = {},
    _auras = {},
    _quests = {},
    _groupMembers = {},
    _inRaid = false,
    _mapID = 1428,
    _mapNames = {
        [1428] = "黑石山",
        [1453] = "暴风城",
    },
    _subZone = "黑石塔下层",
    _playerPos = { x = 0.421, y = 0.615 },
    _waypoint = nil,
    _worldMapShown = false,
    _worldMapID = 1428,
    _worldMapCursor = { x = 0.50, y = 0.50 },
    _now = 1766022000,
    _chatMessages = {},
    _focusedBox = nil,
    _sentAddonMsgs = {},
    _chatFilters = {},
}

-- Reset all mock WoW runtime state and SavedVariables between test cases.
function MockWoW.Reset()
    MockWoW._inCombat = false
    MockWoW._secretSet = {}
    MockWoW._units = {}
    MockWoW._auras = {}
    MockWoW._quests = {}
    MockWoW._groupMembers = {}
    MockWoW._inRaid = false
    MockWoW._mapID = 1428
    MockWoW._subZone = "黑石塔下层"
    MockWoW._playerPos = { x = 0.421, y = 0.615 }
    MockWoW._waypoint = nil
    MockWoW._worldMapShown = false
    MockWoW._chatMessages = {}
    MockWoW._sentAddonMsgs = {}
    if MockWoW._focusedBox and MockWoW._focusedBox.ClearFocus then
        MockWoW._focusedBox:ClearFocus()
    end
    MockWoW._focusedBox = nil
    _G.WowNoteDB = nil
    _G.WowNoteCharDB = nil
end

-- Toggle simulated combat lockdown state.
function MockWoW.SetInCombat(flag)
    MockWoW._inCombat = not not flag
end

-- Create a simulated WoW 12.0/1.60.1 Secret Value proxy
function MockWoW.MakeSecret(rawVal)
    local proxy = setmetatable({ _raw = rawVal }, {
        __tostring = function()
            error("Attempt to convert secret value to string")
        end,
        __concat = function()
            error("Attempt to concatenate secret value")
        end,
    })
    MockWoW._secretSet[proxy] = true
    return proxy
end

-- Dispatch a simulated TooltipDataProcessor post-call event to registered listeners.
function MockWoW.FireTooltip(dataType, data)
    local list = MockWoW._tooltipCallbacks[dataType]
    if list then
        for i = 1, #list do
            list[i](_G.GameTooltip, data)
        end
    end
end

-- Create a lightweight mock WoW UI Frame/EditBox/Button widget with script and focus stubs.
function MockWoW.CreateMockFrame(frameType, name, parent)
    local f = {
        _type = frameType,
        _name = name,
        _parent = parent,
        _shown = true,
        _text = "",
        _cursorPos = 0,
        _hasFocus = false,
        _checked = false,
        _width = 300,
        _height = 200,
        _scripts = {},
        _hooks = {},
    }

    -- Set frame width and height.
    function f:SetSize(w, h) self._width, self._height = w, h end
    -- Set frame width.
    function f:SetWidth(w) self._width = w end
    -- Set frame height.
    function f:SetHeight(h) self._height = h end
    -- Return frame width and height.
    function f:GetSize() return self._width, self._height end
    -- Return frame width.
    function f:GetWidth() return self._width end
    -- Return frame height.
    function f:GetHeight() return self._height end
    -- No-op anchor setter stub.
    function f:SetPoint(...) end
    -- No-op clear anchors stub.
    function f:ClearAllPoints() end
    -- Return default centered anchor info.
    function f:GetPoint() return "CENTER", _G.UIParent, "CENTER", 0, 0 end
    -- No-op frame strata setter stub.
    function f:SetFrameStrata() end
    -- No-op frame level setter stub.
    function f:SetFrameLevel() end
    -- No-op toplevel flag stub.
    function f:SetToplevel() end
    -- Mark the mock frame as raised to top.
    function f:Raise() self._raised = true end
    -- No-op screen clamping stub.
    function f:SetClampedToScreen() end
    -- No-op mouse input toggle stub.
    function f:EnableMouse() end
    -- No-op keyboard input toggle stub.
    function f:EnableKeyboard() end
    -- No-op movable flag stub.
    function f:SetMovable() end
    -- No-op resizable flag stub.
    function f:SetResizable() end
    -- No-op resize bounds stub.
    function f:SetResizeBounds() end
    -- No-op legacy min resize stub.
    function f:SetMinResize() end
    -- No-op drag registration stub.
    function f:RegisterForDrag() end
    -- No-op click registration stub.
    function f:RegisterForClicks() end
    -- No-op event registration stub.
    function f:RegisterEvent() end
    -- No-op start moving stub.
    function f:StartMoving() end
    -- No-op start sizing stub.
    function f:StartSizing() end
    -- No-op stop moving or sizing stub.
    function f:StopMovingOrSizing() end
    -- No-op backdrop setter stub.
    function f:SetBackdrop() end
    -- No-op backdrop color setter stub.
    function f:SetBackdropColor() end
    -- No-op backdrop border color setter stub.
    function f:SetBackdropBorderColor() end
    -- No-op normal texture setter stub.
    function f:SetNormalTexture() end
    -- No-op highlight texture setter stub.
    function f:SetHighlightTexture() end
    -- No-op pushed texture setter stub.
    function f:SetPushedTexture() end
    -- No-op scroll child setter stub.
    function f:SetScrollChild() end
    -- No-op multiline toggle stub.
    function f:SetMultiLine() end
    -- No-op autofocus toggle stub.
    function f:SetAutoFocus() end
    -- No-op font object setter stub.
    function f:SetFontObject() end
    -- No-op max letters setter stub.
    function f:SetMaxLetters() end
    -- No-op text insets setter stub.
    function f:SetTextInsets() end
    -- No-op horizontal justification setter stub.
    function f:SetJustifyH() end
    -- No-op word wrap toggle stub.
    function f:SetWordWrap() end
    -- No-op text color setter stub.
    function f:SetTextColor() end
    -- No-op enabled state setter stub.
    function f:SetEnabled() end
    -- No-op highlight text stub.
    function f:HighlightText() end
    -- Mark the mock frame as shown.
    function f:Show() self._shown = true end
    -- Mark the mock frame as hidden and invoke OnHide if set.
    function f:Hide()
        self._shown = false
        if self._scripts.OnHide then self._scripts.OnHide(self) end
    end
    -- Return whether the mock frame is shown.
    function f:IsShown() return self._shown end
    -- Return whether the mock frame is visible.
    function f:IsVisible() return self._shown end
    -- Set EditBox/FontString text, move cursor to end, and fire OnTextChanged handlers.
    function f:SetText(t)
        self._text = tostring(t or "")
        self._cursorPos = #self._text
        if self._scripts.OnTextChanged then self._scripts.OnTextChanged(self, false) end
        if self._hooks.OnTextChanged then
            for i = 1, #self._hooks.OnTextChanged do self._hooks.OnTextChanged[i](self, false) end
        end
    end
    -- Return the current text of the mock EditBox/FontString.
    function f:GetText() return self._text end
    -- Insert text at the current cursor position in the mock EditBox.
    function f:Insert(str)
        local before = self._text:sub(1, self._cursorPos)
        local after = self._text:sub(self._cursorPos + 1)
        self._text = before .. tostring(str or "") .. after
        self._cursorPos = #before + #tostring(str or "")
    end
    -- Set the cursor position in the mock EditBox.
    function f:SetCursorPosition(pos) self._cursorPos = pos or 0 end
    -- Return the current cursor position in the mock EditBox.
    function f:GetCursorPosition() return self._cursorPos end
    -- Focus the mock EditBox, unfocusing any previously focused box, and fire focus hooks.
    function f:SetFocus()
        if MockWoW._focusedBox and MockWoW._focusedBox ~= self then
            MockWoW._focusedBox:ClearFocus()
        end
        self._hasFocus = true
        MockWoW._focusedBox = self
        if self._hooks.OnEditFocusGained then
            for i = 1, #self._hooks.OnEditFocusGained do self._hooks.OnEditFocusGained[i](self) end
        end
    end
    -- Clear focus from the mock EditBox and fire OnEditFocusLost hooks.
    function f:ClearFocus()
        self._hasFocus = false
        if MockWoW._focusedBox == self then
            MockWoW._focusedBox = nil
        end
        if self._hooks.OnEditFocusLost then
            for i = 1, #self._hooks.OnEditFocusLost do self._hooks.OnEditFocusLost[i](self) end
        end
    end
    -- Return whether the mock EditBox currently has focus.
    function f:HasFocus() return self._hasFocus end
    -- Set the checked state of a mock CheckButton.
    function f:SetChecked(v) self._checked = not not v end
    -- Return the checked state of a mock CheckButton.
    function f:GetChecked() return self._checked end
    -- Assign a script handler on the mock frame.
    function f:SetScript(ev, fn) self._scripts[ev] = fn end
    -- Return the primary script handler assigned for the given event.
    function f:GetScript(ev) return self._scripts[ev] end
    -- Append a post-hook script handler on the mock frame.
    function f:HookScript(ev, fn)
        self._hooks[ev] = self._hooks[ev] or {}
        table.insert(self._hooks[ev], fn)
    end
    -- Create a child mock FontString.
    function f:CreateFontString()
        return MockWoW.CreateMockFrame("FontString", nil, self)
    end
    -- Create a child mock Texture.
    function f:CreateTexture()
        return MockWoW.CreateMockFrame("Texture", nil, self)
    end

    if name then
        _G[name] = f
    end
    return f
end

-- Install all mock WoW 1.60.1 global APIs, namespaces, and frames into _G.
function MockWoW.Install()
    _G.UIParent = MockWoW.CreateMockFrame("Frame", "UIParent")
    _G.UISpecialFrames = {}
    _G.SlashCmdList = {}
    _G.GameTooltip = {
        SetOwner = function() end,
        SetText = function() end,
        AddLine = function() end,
        Show = function() end,
        Hide = function() end,
    }
    _G.DEFAULT_CHAT_FRAME = {
        AddMessage = function(_, msg)
            MockWoW._chatMessages[#MockWoW._chatMessages + 1] = msg
        end,
    }
    _G.Minimap = MockWoW.CreateMockFrame("Frame", "Minimap")
    _G.Minimap.GetCenter = function() return 100, 100 end
    _G.Minimap.GetEffectiveScale = function() return 1 end
    _G.GetCursorPosition = function() return 100, 100 end

    _G.CreateFrame = MockWoW.CreateMockFrame
    _G.GetLocale = function() return "zhCN" end
    _G.GetBuildInfo = function() return "1.60.1", "60100", "Dec 18 2026", 16001 end
    _G.time = function() return MockWoW._now end
    _G.date = os.date
    _G.GetTime = os.clock
    _G.debugstack = function() return "mock stack trace" end
    _G.InCombatLockdown = function() return MockWoW._inCombat end
    _G.issecretvalue = function(val) return MockWoW._secretSet[val] == true end

    _G.C_Timer = {
        NewTimer = function(_, fn)
            fn()
            return { Cancel = function() end }
        end,
        After = function(_, fn) fn() end,
    }

    _G.hooksecurefunc = function(tblOrName, fnNameOrHook, maybeHook)
        local targetTbl, fnName, hookFn
        if type(tblOrName) == "string" then
            targetTbl = _G
            fnName = tblOrName
            hookFn = fnNameOrHook
        else
            targetTbl = tblOrName
            fnName = fnNameOrHook
            hookFn = maybeHook
        end
        local orig = targetTbl[fnName]
        targetTbl[fnName] = function(...)
            local r1, r2, r3 = nil, nil, nil
            if orig then
                r1, r2, r3 = orig(...)
            end
            hookFn(...)
            return r1, r2, r3
        end
    end

    _G.ChatEdit_InsertLink = function() return false end
    _G.HandleModifiedItemClick = function() return false end
    _G.SetItemRef = function() end
    _G.C_ChatInfo = {
        RegisterAddonMessagePrefix = function() return true end,
        SendAddonMessage = function(prefix, msg, channel, target)
            MockWoW._sentAddonMsgs[#MockWoW._sentAddonMsgs + 1] = {
                prefix = prefix,
                msg = msg,
                channel = channel,
                target = target,
            }
            return true
        end,
    }
    _G.ChatFrame_AddMessageEventFilter = function(event, fn)
        MockWoW._chatFilters[event] = MockWoW._chatFilters[event] or {}
        table.insert(MockWoW._chatFilters[event], fn)
    end

    _G.UnitExists = function(unit) return MockWoW._units[unit] ~= nil end
    _G.UnitName = function(unit)
        local u = MockWoW._units[unit]
        if not u then return nil end
        return u.name, u.realm
    end
    _G.UnitIsPlayer = function(unit)
        local u = MockWoW._units[unit]
        return u and u.isPlayer or false
    end

    _G.GetNumGroupMembers = function() return #MockWoW._groupMembers end
    _G.IsInRaid = function() return MockWoW._inRaid end
    _G.GetRealZoneText = function() return MockWoW._mapNames[MockWoW._mapID] or "未知区域" end
    _G.GetSubZoneText = function() return MockWoW._subZone end

    _G.C_Map = {
        GetBestMapForUnit = function() return MockWoW._mapID end,
        GetMapInfo = function(id)
            local name = MockWoW._mapNames[id]
            return name and { mapID = id, name = name } or nil
        end,
        GetPlayerMapPosition = function()
            if not MockWoW._playerPos then return nil end
            local pos = MockWoW._playerPos
            return { GetXY = function() return pos.x, pos.y end }
        end,
        HasUserWaypoint = function() return MockWoW._waypoint ~= nil end,
        GetUserWaypoint = function()
            if not MockWoW._waypoint then return nil end
            local wp = MockWoW._waypoint
            return {
                uiMapID = wp.mapID,
                position = { GetXY = function() return wp.x, wp.y end },
            }
        end,
        GetUserWaypointHyperlink = function()
            if not MockWoW._waypoint then return nil end
            return MockWoW._waypoint.link
        end,
    }

    _G.C_UnitAuras = {
        GetAuraDataByIndex = function(unit, idx, filter)
            local uAuras = MockWoW._auras[unit]
            if not uAuras or not uAuras[filter] then return nil end
            return uAuras[filter][idx]
        end,
    }

    _G.C_Spell = {
        GetSpellInfo = function(id)
            if id == 133 then return { name = "火球术", spellID = 133 } end
            return nil
        end,
        GetSpellLink = function(id)
            if id == 133 then return "|cff71d5ff|Hspell:133:0|h[火球术]|h|r" end
            return nil
        end,
    }

    _G.C_Item = {
        GetItemInfo = function(id)
            if id == 19019 then
                return "雷霆之怒，逐风者的祝福之剑", "|cffff8000|Hitem:19019::::::::60:::::::|h[雷霆之怒，逐风者的祝福之剑]|h|r"
            end
            return nil
        end,
    }

    _G.C_Container = {}

    _G.C_QuestLog = {
        GetNumQuestLogEntries = function() return #MockWoW._quests end,
        GetInfo = function(i) return MockWoW._quests[i] end,
        GetTitleForQuestID = function(id)
            for i = 1, #MockWoW._quests do
                if MockWoW._quests[i].questID == id then
                    return MockWoW._quests[i].title
                end
            end
            return nil
        end,
    }
    _G.GetQuestLink = function(id)
        local title = _G.C_QuestLog.GetTitleForQuestID(id)
        if title then
            return string.format("|cffffff00|Hquest:%d:60|h[%s]|h|r", id, title)
        end
        return nil
    end

    _G.Enum = {
        TooltipDataType = {
            Item = 0,
            Spell = 1,
            Unit = 2,
            UnitAura = 7,
            Quest = 8,
        },
    }

    _G.TooltipDataProcessor = {
        AddTooltipPostCall = function(dataType, fn)
            MockWoW._tooltipCallbacks[dataType] = MockWoW._tooltipCallbacks[dataType] or {}
            table.insert(MockWoW._tooltipCallbacks[dataType], fn)
        end,
    }

    local mockCanvas = MockWoW.CreateMockFrame("Frame")
    local mockScrollContainer = MockWoW.CreateMockFrame("Frame")
    mockScrollContainer:SetScript("OnMouseUp", function() end)
    mockScrollContainer.GetNormalizedCursorPosition = function()
        return MockWoW._worldMapCursor.x, MockWoW._worldMapCursor.y
    end

    _G.WorldMapFrame = {
        IsShown = function() return MockWoW._worldMapShown end,
        GetMapID = function() return MockWoW._worldMapID end,
        ScrollContainer = mockScrollContainer,
        GetCanvas = function() return mockCanvas end,
        BorderFrame = MockWoW.CreateMockFrame("Frame"),
    }
end

return MockWoW
