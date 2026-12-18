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

function MockWoW.FireTooltip(dataType, data)
    local list = MockWoW._tooltipCallbacks[dataType]
    if list then
        for i = 1, #list do
            list[i](_G.GameTooltip, data)
        end
    end
end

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

    function f:SetSize(w, h) self._width, self._height = w, h end
    function f:SetWidth(w) self._width = w end
    function f:SetHeight(h) self._height = h end
    function f:GetSize() return self._width, self._height end
    function f:GetWidth() return self._width end
    function f:GetHeight() return self._height end
    function f:SetPoint(...) end
    function f:ClearAllPoints() end
    function f:GetPoint() return "CENTER", _G.UIParent, "CENTER", 0, 0 end
    function f:SetFrameStrata() end
    function f:SetFrameLevel() end
    function f:SetToplevel() end
    function f:Raise() self._raised = true end
    function f:SetClampedToScreen() end
    function f:EnableMouse() end
    function f:EnableKeyboard() end
    function f:SetMovable() end
    function f:SetResizable() end
    function f:SetResizeBounds() end
    function f:SetMinResize() end
    function f:RegisterForDrag() end
    function f:RegisterForClicks() end
    function f:RegisterEvent() end
    function f:StartMoving() end
    function f:StartSizing() end
    function f:StopMovingOrSizing() end
    function f:SetBackdrop() end
    function f:SetBackdropColor() end
    function f:SetBackdropBorderColor() end
    function f:SetNormalTexture() end
    function f:SetHighlightTexture() end
    function f:SetPushedTexture() end
    function f:SetScrollChild() end
    function f:SetMultiLine() end
    function f:SetAutoFocus() end
    function f:SetFontObject() end
    function f:SetMaxLetters() end
    function f:SetTextInsets() end
    function f:SetJustifyH() end
    function f:SetWordWrap() end
    function f:SetTextColor() end
    function f:SetEnabled() end
    function f:HighlightText() end
    function f:Show() self._shown = true end
    function f:Hide()
        self._shown = false
        if self._scripts.OnHide then self._scripts.OnHide(self) end
    end
    function f:IsShown() return self._shown end
    function f:IsVisible() return self._shown end
    function f:SetText(t)
        self._text = tostring(t or "")
        self._cursorPos = #self._text
        if self._scripts.OnTextChanged then self._scripts.OnTextChanged(self, false) end
        if self._hooks.OnTextChanged then
            for i = 1, #self._hooks.OnTextChanged do self._hooks.OnTextChanged[i](self, false) end
        end
    end
    function f:GetText() return self._text end
    function f:Insert(str)
        local before = self._text:sub(1, self._cursorPos)
        local after = self._text:sub(self._cursorPos + 1)
        self._text = before .. tostring(str or "") .. after
        self._cursorPos = #before + #tostring(str or "")
    end
    function f:SetCursorPosition(pos) self._cursorPos = pos or 0 end
    function f:GetCursorPosition() return self._cursorPos end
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
    function f:ClearFocus()
        self._hasFocus = false
        if MockWoW._focusedBox == self then
            MockWoW._focusedBox = nil
        end
        if self._hooks.OnEditFocusLost then
            for i = 1, #self._hooks.OnEditFocusLost do self._hooks.OnEditFocusLost[i](self) end
        end
    end
    function f:HasFocus() return self._hasFocus end
    function f:SetChecked(v) self._checked = not not v end
    function f:GetChecked() return self._checked end
    function f:SetScript(ev, fn) self._scripts[ev] = fn end
    function f:GetScript(ev) return self._scripts[ev] end
    function f:HookScript(ev, fn)
        self._hooks[ev] = self._hooks[ev] or {}
        table.insert(self._hooks[ev], fn)
    end
    function f:CreateFontString()
        return MockWoW.CreateMockFrame("FontString", nil, self)
    end
    function f:CreateTexture()
        return MockWoW.CreateMockFrame("Texture", nil, self)
    end

    if name then
        _G[name] = f
    end
    return f
end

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
