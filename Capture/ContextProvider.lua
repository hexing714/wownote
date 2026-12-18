local _, ns = ...
if type(ns) ~= "table" then
    ns = _G and _G.WowNote or {}
end

local ContextProvider = {}

--------------------------------------------------------------------------------
-- Link Parsing & Unified Entity Formatting
--------------------------------------------------------------------------------
-- Extract the readable display name from a WoW hyperlink or color-coded string.
function ContextProvider:StripHyperlinkToName(link)
    if type(link) ~= "string" then
        return ""
    end
    -- Standard WoW hyperlink: |cffxxxxxx|Htype:...|h[Display Name]|h|r
    local bracketed = link:match("|h%[(.-)%]|h")
    if bracketed and bracketed ~= "" then
        return bracketed
    end
    local plainH = link:match("|h(.-)|h")
    if plainH and plainH ~= "" then
        return plainH
    end
    -- Strip color codes if any
    local clean = link:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return ns.Trim(clean)
end

-- Format a captured entity as plain text or a native WoW hyperlink based on insertFormat.
function ContextProvider:FormatEntity(entity, formatOverride)
    if type(entity) == "string" then
        return entity
    end
    if type(entity) ~= "table" then
        return ""
    end

    local fmt = formatOverride
    if not fmt and ns.Storage then
        fmt = ns.Storage:GetSetting("insertFormat")
    end
    fmt = fmt or "plain"

    local name = entity.name or ""
    if fmt == "link" and entity.link and entity.link ~= "" then
        if entity.suffix and entity.suffix ~= "" then
            return entity.link .. " " .. entity.suffix
        end
        return entity.link
    end

    -- Plain text format
    local base
    if entity.kind == "location" or entity.kind == "waypoint" then
        base = entity.display or name
    elseif entity.kind == "player" then
        base = name
    else
        base = string.format("[%s]", name)
    end

    if entity.suffix and entity.suffix ~= "" then
        return base .. " " .. entity.suffix
    end
    return base
end

--------------------------------------------------------------------------------
-- Location & Coordinates (C_Map)
--------------------------------------------------------------------------------
-- Read the player's current map, subzone, and coordinates (degrading gracefully in instances).
function ContextProvider:GetCurrentLocation()
    local SG = ns.SecretGuard
    local mapID = nil
    local mapName = nil
    local subZone = nil
    local xPct, yPct = nil, nil

    if _G.C_Map and _G.C_Map.GetBestMapForUnit then
        local ok, id = SG.SafeCall("C_Map.GetBestMapForUnit", _G.C_Map.GetBestMapForUnit, "player")
        if ok and type(id) == "number" then
            mapID = id
        end
    end

    if mapID and _G.C_Map and _G.C_Map.GetMapInfo then
        local ok, info = SG.SafeCall("C_Map.GetMapInfo", _G.C_Map.GetMapInfo, mapID)
        if ok and type(info) == "table" then
            mapName = SG.SafeString(info.name, nil, "MapInfo.name")
        end
    end

    if not mapName and _G.GetRealZoneText then
        local ok, z = SG.SafeCall("GetRealZoneText", _G.GetRealZoneText)
        if ok then
            mapName = SG.SafeString(z, nil, "GetRealZoneText")
        end
    end

    if _G.GetSubZoneText then
        local ok, sz = SG.SafeCall("GetSubZoneText", _G.GetSubZoneText)
        if ok then
            local s = SG.SafeString(sz, nil, "GetSubZoneText")
            if s and s ~= "" and s ~= mapName then
                subZone = s
            end
        end
    end

    if mapID and _G.C_Map and _G.C_Map.GetPlayerMapPosition then
        local ok, pos = SG.SafeCall("C_Map.GetPlayerMapPosition", _G.C_Map.GetPlayerMapPosition, mapID, "player")
        if ok and pos and type(pos.GetXY) == "function" then
            local okXY, px, py = SG.SafeCall("pos:GetXY", pos.GetXY, pos)
            if okXY and type(px) == "number" and type(py) == "number" and (px > 0 or py > 0) then
                xPct = px * 100
                yPct = py * 100
            end
        end
    end

    if not mapName or mapName == "" then
        return nil, "no_location"
    end

    local zoneLabel = subZone and (mapName .. " - " .. subZone) or mapName
    local display
    local link = nil
    if xPct and yPct then
        display = string.format("%s (%.1f, %.1f)", zoneLabel, xPct, yPct)
        if mapID then
            link = string.format("|cffffff00|Hworldmap:%d:%d:%d|h[%s %.1f, %.1f]|h|r",
                mapID, math.floor(xPct * 100), math.floor(yPct * 100), mapName, xPct, yPct)
        end
    else
        -- Instance / dungeon fallback without coordinates
        display = zoneLabel
    end

    return {
        kind = "location",
        name = mapName,
        subZone = subZone,
        mapID = mapID,
        x = xPct,
        y = yPct,
        display = display,
        link = link,
    }, nil
end

--------------------------------------------------------------------------------
-- Unit Capture (Target, Mouseover, Party/Raid)
--------------------------------------------------------------------------------
-- Capture structured metadata for a unit token (target, mouseover, party/raid) via SecretGuard.
function ContextProvider:GetUnitEntity(unit)
    local SG = ns.SecretGuard
    if not _G.UnitExists then
        return nil, "api_unavailable"
    end

    local okEx, exists = SG.SafeCall("UnitExists:" .. tostring(unit), _G.UnitExists, unit)
    if not okEx then
        return nil, exists -- "secret" or "error"
    end
    if not exists then
        return nil, "no_unit"
    end

    local okName, rawName, rawRealm = SG.SafeCall("UnitName:" .. tostring(unit), _G.UnitName, unit)
    if not okName then
        return nil, rawName -- "secret" or "error"
    end

    local name, nameErr = SG.SafeString(rawName, nil, "UnitName:" .. tostring(unit))
    if not name or name == "" then
        return nil, nameErr or "no_name"
    end

    local realm = SG.SafeString(rawRealm, nil, "UnitRealm:" .. tostring(unit))
    local okPlayer, isPlayer = SG.SafeCall("UnitIsPlayer:" .. tostring(unit), _G.UnitIsPlayer, unit)
    isPlayer = okPlayer and not not isPlayer

    local includeRealm = ns.Storage and ns.Storage:GetSetting("includeRealmName") or false
    local displayName = name
    if isPlayer and includeRealm and realm and realm ~= "" then
        displayName = name .. "-" .. realm
    end

    local entity = {
        kind = isPlayer and "player" or "npc",
        name = displayName,
        rawName = name,
        realm = realm,
        unit = unit,
    }

    if isPlayer then
        entity.link = string.format("|Hplayer:%s|h[%s]|h", displayName, displayName)
    else
        local includeCoords = ns.Storage and ns.Storage:GetSetting("includeCoordsOnNpc")
        if includeCoords == nil then
            includeCoords = true
        end
        if includeCoords then
            local loc = self:GetCurrentLocation()
            if loc and loc.display then
                entity.suffix = "(" .. loc.display .. ")"
            end
        end
    end

    return entity, nil
end

--------------------------------------------------------------------------------
-- Auras (Buffs & Debuffs via C_UnitAuras)
--------------------------------------------------------------------------------
local AURA_FILTERS = { "HELPFUL", "HARMFUL" }

-- Collect helpful and harmful auras on a unit using C_UnitAuras with Secret Value protection.
function ContextProvider:GetUnitAuras(unit)
    local SG = ns.SecretGuard
    local list = {}
    local secretBlocked = false

    if not (_G.C_UnitAuras and _G.C_UnitAuras.GetAuraDataByIndex) then
        return list, false, "api_unavailable"
    end

    for f = 1, #AURA_FILTERS do
        local filter = AURA_FILTERS[f]
        for idx = 1, 40 do
            local ok, aura = SG.SafeCall("GetAuraDataByIndex:" .. unit, _G.C_UnitAuras.GetAuraDataByIndex, unit, idx, filter)
            if not ok then
                if aura == "secret" then
                    secretBlocked = true
                end
                break
            end
            if not aura then
                break
            end
            local rawName, fieldErr = SG.SafeTableField(aura, "name", "Aura.name")
            local name, nErr = nil, fieldErr
            if not fieldErr then
                name, nErr = SG.SafeString(rawName, nil, "Aura.name")
            end
            if nErr == "secret" then
                secretBlocked = true
            elseif name and name ~= "" then
                local rawSpellId = SG.SafeTableField(aura, "spellId", "Aura.spellId")
                local spellId = SG.SafeNumber(rawSpellId, nil, "Aura.spellId")
                local link = nil
                if spellId and _G.C_Spell and _G.C_Spell.GetSpellLink then
                    local okL, sLink = SG.SafeCall("C_Spell.GetSpellLink", _G.C_Spell.GetSpellLink, spellId)
                    if okL then
                        link = SG.SafeString(sLink, nil, "SpellLink")
                    end
                end
                if not link and spellId then
                    link = string.format("|cff71d5ff|Hspell:%d:0|h[%s]|h|r", spellId, name)
                end
                list[#list + 1] = {
                    kind = "aura",
                    name = name,
                    spellId = spellId,
                    filter = filter,
                    unit = unit,
                    link = link,
                    label = string.format("[%s] %s", filter == "HELPFUL" and "Buff" or "Debuff", name),
                }
            end
        end
    end

    return list, secretBlocked, nil
end

--------------------------------------------------------------------------------
-- Active Quests (C_QuestLog)
--------------------------------------------------------------------------------
-- Retrieve all non-header active quests from C_QuestLog with clickable quest hyperlinks.
function ContextProvider:GetActiveQuests()
    local SG = ns.SecretGuard
    local list = {}

    if not (_G.C_QuestLog and _G.C_QuestLog.GetNumQuestLogEntries and _G.C_QuestLog.GetInfo) then
        return list, "api_unavailable"
    end

    local okNum, numEntries = SG.SafeCall("C_QuestLog.GetNumQuestLogEntries", _G.C_QuestLog.GetNumQuestLogEntries)
    if not okNum or type(numEntries) ~= "number" then
        return list, "error"
    end

    for i = 1, numEntries do
        local okInfo, info = SG.SafeCall("C_QuestLog.GetInfo", _G.C_QuestLog.GetInfo, i)
        if okInfo and type(info) == "table" and not info.isHeader and not info.isHidden then
            local title = SG.SafeString(info.title, nil, "QuestInfo.title")
            local questID = SG.SafeNumber(info.questID, nil, "QuestInfo.questID")
            if title and title ~= "" then
                local link = nil
                if questID and _G.GetQuestLink then
                    local okL, qLink = SG.SafeCall("GetQuestLink", _G.GetQuestLink, questID)
                    if okL then
                        link = SG.SafeString(qLink, nil, "QuestLink")
                    end
                end
                if not link and questID then
                    link = string.format("|cffffff00|Hquest:%d:%d|h[%s]|h|r",
                        questID, tonumber(info.level) or 0, title)
                end
                list[#list + 1] = {
                    kind = "quest",
                    name = title,
                    questID = questID,
                    level = info.level,
                    link = link,
                    label = info.level and string.format("[%d] %s", info.level, title) or title,
                }
            end
        end
    end

    return list, nil
end

--------------------------------------------------------------------------------
-- Party / Raid Members
--------------------------------------------------------------------------------
-- Retrieve all readable party or raid member entities in the player's current group.
function ContextProvider:GetPartyMembers()
    local SG = ns.SecretGuard
    local members = {}
    local secretBlocked = false

    local numMembers = 0
    if _G.GetNumGroupMembers then
        local ok, n = SG.SafeCall("GetNumGroupMembers", _G.GetNumGroupMembers)
        if ok and type(n) == "number" then
            numMembers = n
        end
    end
    if numMembers <= 0 then
        return members, false
    end

    local inRaid = false
    if _G.IsInRaid then
        local ok, r = SG.SafeCall("IsInRaid", _G.IsInRaid)
        inRaid = ok and not not r
    end

    local units = {}
    if inRaid then
        for i = 1, numMembers do
            units[#units + 1] = "raid" .. i
        end
    else
        units[#units + 1] = "player"
        for i = 1, numMembers - 1 do
            units[#units + 1] = "party" .. i
        end
    end

    for i = 1, #units do
        local ent, err = self:GetUnitEntity(units[i])
        if ent then
            members[#members + 1] = ent
        elseif err == "secret" then
            secretBlocked = true
        end
    end

    return members, secretBlocked
end

ns.ContextProvider = ContextProvider
return ContextProvider
