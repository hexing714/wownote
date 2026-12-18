local _, ns = ...
if type(ns) ~= "table" then
    ns = _G and _G.WowNote or {}
end

local TooltipCapture = {
    _initialized = false,
    _lastHovered = nil,
    _recent = nil,
}

local KIND_LABELS = {
    item = "物品",
    spell = "技能",
    aura = "光环",
    unit = "单位",
    player = "玩家",
    npc = "NPC",
    quest = "任务",
    location = "位置",
    waypoint = "图钉",
}

-- Register TooltipDataProcessor post-calls and initialize the recent-entity ring buffer.
function TooltipCapture:Init()
    if self._initialized then
        return
    end
    self._initialized = true
    self._recent = ns.RingBuffer and ns.RingBuffer.New(ns.RECENT_ENTITY_CAPACITY or 15) or nil

    local tdp = _G and _G.TooltipDataProcessor
    local enumTypes = _G and _G.Enum and _G.Enum.TooltipDataType
    if tdp and type(tdp.AddTooltipPostCall) == "function" and enumTypes then
        local watched = {
            { enumTypes.Unit,     "unit" },
            { enumTypes.Spell,    "spell" },
            { enumTypes.UnitAura, "aura" },
            { enumTypes.Item,     "item" },
            { enumTypes.Quest,    "quest" },
        }
        for i = 1, #watched do
            local dataType, kind = watched[i][1], watched[i][2]
            if dataType ~= nil then
                local ctx = "TooltipCapture:" .. kind
                tdp.AddTooltipPostCall(dataType, function(tooltip, data)
                    ns.SafeCall(ctx, self.OnTooltipData, self, kind, tooltip, data)
                end)
            end
        end
        if ns.Logger then
            ns.Logger:Info("TooltipCapture", "Registered TooltipDataProcessor post-calls")
        end
    else
        if ns.Logger then
            ns.Logger:Warn("TooltipCapture", "TooltipDataProcessor or Enum.TooltipDataType unavailable")
        end
    end
end

-- Record a captured entity as the latest hovered target and push it into the recent ring buffer.
function TooltipCapture:RecordEntity(entity)
    if type(entity) ~= "table" or not entity.name or entity.name == "" then
        return
    end
    entity.capturedAt = ns.GetTimestamp and ns.GetTimestamp() or os.time()
    entity.kindLabel = KIND_LABELS[entity.kind] or entity.kind or ""
    self._lastHovered = entity

    if not self._recent then
        return
    end

    -- Deduplicate: avoid pushing identical consecutive entity
    local newest = self._recent:GetNewest(1)
    if newest and newest.kind == entity.kind and newest.name == entity.name and newest.id == entity.id then
        newest.capturedAt = entity.capturedAt
        newest.link = entity.link or newest.link
        return
    end

    self._recent:Push(entity)
    if ns.Logger then
        ns.Logger:Trace("TooltipCapture", string.format("Cached [%s] %s", tostring(entity.kind), tostring(entity.name)))
    end
end

-- Extract normalized entity metadata from TooltipDataProcessor payload tables via SecretGuard.
function TooltipCapture:ExtractFromTooltipData(kind, data)
    local SG = ns.SecretGuard
    if type(data) ~= "table" then
        return nil
    end

    local id = SG.SafeNumber(SG.SafeTableField(data, "id", "TooltipData.id"), nil, "TooltipData.id")
    local lines = SG.SafeTableField(data, "lines", "TooltipData.lines")
    local firstLine = nil
    if type(lines) == "table" and type(lines[1]) == "table" then
        local rawLeft = SG.SafeTableField(lines[1], "leftText", "TooltipData.lines[1].leftText")
        firstLine = SG.SafeString(rawLeft, nil, "TooltipData.leftText")
    end

    if kind == "item" then
        local name, link = firstLine, nil
        local rawLink = SG.SafeTableField(data, "hyperlink", "TooltipData.hyperlink")
        link = SG.SafeString(rawLink, nil, "TooltipData.hyperlink")
        if id and _G.C_Item and _G.C_Item.GetItemInfo then
            local ok, iName, iLink = SG.SafeCall("C_Item.GetItemInfo", _G.C_Item.GetItemInfo, id)
            if ok then
                name = SG.SafeString(iName, name, "ItemInfo.name")
                link = SG.SafeString(iLink, link, "ItemInfo.link")
            end
        end
        if not name or name == "" then
            return nil
        end
        return { kind = "item", id = id, name = name, link = link }

    elseif kind == "spell" or kind == "aura" then
        local name, link = firstLine, nil
        if id and _G.C_Spell and _G.C_Spell.GetSpellInfo then
            local ok, info = SG.SafeCall("C_Spell.GetSpellInfo", _G.C_Spell.GetSpellInfo, id)
            if ok and type(info) == "table" then
                name = SG.SafeString(info.name, name, "SpellInfo.name")
            end
        end
        if id and _G.C_Spell and _G.C_Spell.GetSpellLink then
            local ok, sLink = SG.SafeCall("C_Spell.GetSpellLink", _G.C_Spell.GetSpellLink, id)
            if ok then
                link = SG.SafeString(sLink, nil, "SpellInfo.link")
            end
        end
        if not name or name == "" then
            return nil
        end
        if not link and id then
            link = string.format("|cff71d5ff|Hspell:%d:0|h[%s]|h|r", id, name)
        end
        return { kind = kind, id = id, name = name, link = link }

    elseif kind == "quest" then
        local name = firstLine
        local link = nil
        if id and _G.GetQuestLink then
            local ok, qLink = SG.SafeCall("GetQuestLink", _G.GetQuestLink, id)
            if ok then
                link = SG.SafeString(qLink, nil, "QuestLink")
            end
        end
        if (not name or name == "") and id and _G.C_QuestLog and _G.C_QuestLog.GetTitleForQuestID then
            local ok, qTitle = SG.SafeCall("C_QuestLog.GetTitleForQuestID", _G.C_QuestLog.GetTitleForQuestID, id)
            if ok then
                name = SG.SafeString(qTitle, nil, "QuestTitle")
            end
        end
        if not name or name == "" then
            return nil
        end
        if not link and id then
            link = string.format("|cffffff00|Hquest:%d:0|h[%s]|h|r", id, name)
        end
        return { kind = "quest", id = id, name = name, link = link }

    elseif kind == "unit" then
        -- Prefer live mouseover unit entity if available & readable
        if ns.ContextProvider then
            local ent = ns.ContextProvider:GetUnitEntity("mouseover")
            if ent then
                return ent
            end
        end
        if not firstLine or firstLine == "" then
            return nil
        end
        return { kind = "npc", name = firstLine }
    end

    return nil
end

-- Handle TooltipDataProcessor callbacks with fast-path deduplication for GameTooltip.
function TooltipCapture:OnTooltipData(kind, tooltip, data)
    -- Only track primary GameTooltip (or any tooltip in offline tests)
    if _G.GameTooltip and tooltip and tooltip ~= _G.GameTooltip then
        return
    end
    if type(data) ~= "table" then
        return
    end

    -- Fast-path dedupe before allocating entity table or querying C_Item/C_Spell
    local last = self._lastHovered
    if last and last.kind == kind then
        local SG = ns.SecretGuard
        local rawId = SG.SafeTableField(data, "id", "TooltipData.id")
        local id = SG.SafeNumber(rawId, nil, "TooltipData.id")
        if id and last.id == id then
            last.capturedAt = ns.GetTimestamp and ns.GetTimestamp() or os.time()
            return
        end
    end

    local entity = self:ExtractFromTooltipData(kind, data)
    if entity then
        self:RecordEntity(entity)
    end
end

-- Return the most recently hovered tooltip entity.
function TooltipCapture:GetLastHovered()
    return self._lastHovered
end

-- Return cached recent entities ordered from newest to oldest.
function TooltipCapture:GetRecentEntities()
    if not self._recent then
        return {}
    end
    return self._recent:ToArrayNewestFirst()
end

-- Clear the last hovered entity and empty the recent-entity ring buffer.
function TooltipCapture:ClearRecent()
    self._lastHovered = nil
    if self._recent then
        self._recent:Clear()
    end
end

ns.TooltipCapture = TooltipCapture
return TooltipCapture
