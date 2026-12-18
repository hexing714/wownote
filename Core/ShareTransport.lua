local _, ns = ...
if type(ns) ~= "table" then
    ns = _G and _G.WowNote or {}
end

local ShareTransport = {
    PREFIX = "WOWNOTE1",
    CHUNK_SIZE = 190,
    MAX_CACHED_SHARES = 20,
    MAX_PARTIAL_TRANSFERS = 8,
    _initialized = false,
    _nextShareId = 0,
    _nextTransferId = 0,
    _receivedCache = {},     -- [id] = { id, sender, title, content, receivedAt, source }
    _receivedOrder = {},     -- FIFO list of ids for bounded eviction
    _partials = {},          -- [transferKey] = { sender, title, total, received, parts, startedAt }
}

local CHAT_EVENTS = {
    "CHAT_MSG_WHISPER",
    "CHAT_MSG_PARTY",
    "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_RAID",
    "CHAT_MSG_RAID_LEADER",
    "CHAT_MSG_GUILD",
    "CHAT_MSG_OFFICER",
    "CHAT_MSG_SAY",
    "CHAT_MSG_YELL",
    "CHAT_MSG_INSTANCE_CHAT",
    "CHAT_MSG_INSTANCE_CHAT_LEADER",
    "CHAT_MSG_BN_WHISPER",
}

-- Sanitize and truncate a header field for safe addon-channel packet framing.
local function sanitizeHeaderField(str, maxLen)
    local s = tostring(str or ""):gsub("[\r\n|:]", " ")
    s = ns.Trim(s)
    if #s > (maxLen or 40) then
        s = s:sub(1, maxLen or 40)
    end
    return s
end

--------------------------------------------------------------------------------
-- Bounded Received Cache
--------------------------------------------------------------------------------
-- Store a received shared note in the bounded FIFO cache and return its entry.
function ShareTransport:CacheReceivedShare(sender, title, content, source)
    self._nextShareId = self._nextShareId + 1
    local id = self._nextShareId
    local entry = {
        id = id,
        sender = sender or "Unknown",
        title = title or "",
        content = content or "",
        source = source or "addon",
        receivedAt = ns.GetTimestamp and ns.GetTimestamp() or os.time(),
    }
    self._receivedCache[id] = entry
    self._receivedOrder[#self._receivedOrder + 1] = id

    while #self._receivedOrder > self.MAX_CACHED_SHARES do
        local oldId = table.remove(self._receivedOrder, 1)
        self._receivedCache[oldId] = nil
    end
    return entry
end

-- Look up a cached received share entry by numeric ID.
function ShareTransport:GetCachedShare(id)
    return self._receivedCache[tonumber(id)]
end

-- Build a clickable modern WoW |Haddon:wownote:<id>|h chat hyperlink for a received share.
function ShareTransport:BuildChatLink(entry)
    local L = ns.L or {}
    local titlePart = (entry.title and entry.title ~= "") and (": " .. entry.title) or ""
    local label = string.format("[%s%s]", L.SHARE_LINK_PREFIX or "wownote分享", titlePart)
    -- Official modern WoW addon hyperlink format: |Haddon:<addonName>:<data>|h[label]|h
    return string.format("|cff4fc3f7|Haddon:wownote:%d|h%s|h|r", entry.id, label)
end

--------------------------------------------------------------------------------
-- Outgoing: In-Game Chunked Addon Transfer (Zero-Copy for Receiver!)
--------------------------------------------------------------------------------
-- Resolve the target addon message channel, mapping group channels to INSTANCE_CHAT when needed.
function ShareTransport:ResolveChannel(channel)
    local ch = type(channel) == "string" and channel:upper() or "WHISPER"
    if ch == "PARTY" and _G.IsInGroup and _G.LE_PARTY_CATEGORY_INSTANCE and _G.IsInGroup(_G.LE_PARTY_CATEGORY_INSTANCE) then
        return "INSTANCE_CHAT"
    end
    if ch == "RAID" and _G.IsInGroup and _G.LE_PARTY_CATEGORY_INSTANCE and _G.IsInGroup(_G.LE_PARTY_CATEGORY_INSTANCE) then
        return "INSTANCE_CHAT"
    end
    return ch
end

-- Encrypt, split into chunks, and transmit a note over the addon communication channel.
function ShareTransport:SendToPlayerOrChannel(channel, target, title, plaintext)
    if not (_G.C_ChatInfo and _G.C_ChatInfo.SendAddonMessage) then
        return false, "api_unavailable"
    end
    if not plaintext or plaintext == "" then
        return false, "empty"
    end

    local resolvedChannel = self:ResolveChannel(channel)
    if resolvedChannel == "WHISPER" then
        target = ns.Trim(target or "")
        if target == "" then
            return false, "no_target"
        end
    else
        target = nil
    end

    local encoded = ns.Codec.Encrypt(plaintext)
    local safeTitle = sanitizeHeaderField(title, 36)
    self._nextTransferId = (self._nextTransferId % 9999) + 1
    local txId = tostring(self._nextTransferId)

    local chunkSize = self.CHUNK_SIZE
    local totalChunks = math.max(1, math.ceil(#encoded / chunkSize))

    -- Packet 0 (Header): H:<txId>:<totalChunks>:<title>
    -- Packet i (Data):   D:<txId>:<i>:<chunk>
    local packets = {}
    packets[1] = string.format("H:%s:%d:%s", txId, totalChunks, safeTitle)
    for i = 1, totalChunks do
        local startIdx = (i - 1) * chunkSize + 1
        local piece = encoded:sub(startIdx, startIdx + chunkSize - 1)
        packets[#packets + 1] = string.format("D:%s:%d:%s", txId, i, piece)
    end

    local sendFn = _G.C_ChatInfo.SendAddonMessage
    for i = 1, #packets do
        local pkt = packets[i]
        if i <= 6 or not (_G.C_Timer and _G.C_Timer.After) then
            pcall(sendFn, self.PREFIX, pkt, resolvedChannel, target)
        else
            -- Stagger large notes slightly to respect Blizzard addon throttle
            local delay = (i - 6) * 0.12
            _G.C_Timer.After(delay, function()
                pcall(sendFn, self.PREFIX, pkt, resolvedChannel, target)
            end)
        end
    end

    if ns.Logger then
        ns.Logger:Info("ShareTransport", string.format("Sent %d chunk(s) to %s (%s)",
            totalChunks, resolvedChannel, tostring(target or "-")))
    end
    return true, totalChunks
end

--------------------------------------------------------------------------------
-- Incoming: Reassemble Chunked Addon Messages
--------------------------------------------------------------------------------
-- Evict expired or excess incomplete multi-part addon transfers to bound memory usage.
function ShareTransport:PruneStalePartials()
    local now = ns.GetTimestamp and ns.GetTimestamp() or os.time()
    local count = 0
    local oldestKey, oldestTime = nil, now + 1
    for k, v in pairs(self._partials) do
        if (now - (v.startedAt or 0)) > 30 then
            self._partials[k] = nil
        else
            count = count + 1
            if (v.startedAt or 0) < oldestTime then
                oldestTime = v.startedAt or 0
                oldestKey = k
            end
        end
    end
    if count > self.MAX_PARTIAL_TRANSFERS and oldestKey then
        self._partials[oldestKey] = nil
    end
end

-- Handle incoming CHAT_MSG_ADDON packets, reassemble chunks, decrypt, and print a clickable link.
function ShareTransport:OnAddonMessage(prefix, message, channel, sender)
    if prefix ~= self.PREFIX then
        return
    end
    local SG = ns.SecretGuard
    local safeMsg = SG and SG.SafeString(message, nil, "AddonMsg.msg") or tostring(message or "")
    local safeSender = SG and SG.SafeString(sender, "Unknown", "AddonMsg.sender") or tostring(sender or "Unknown")
    if not safeMsg or safeMsg == "" then
        return
    end

    -- Ignore own echo on PARTY/RAID/GUILD if player name matches
    if _G.UnitName then
        local okMe, myName = SG.SafeCall("UnitName:player", _G.UnitName, "player")
        if okMe and myName and (safeSender == myName or safeSender:match("^([^%-]+)") == myName) then
            -- Allow self-whisper for testing! Only skip group echo.
            if channel ~= "WHISPER" then
                return
            end
        end
    end

    local kind, txId, third, rest = safeMsg:match("^([HD]):([^:]+):(%d+):(.*)$")
    if not kind or not txId then
        return
    end

    local key = safeSender .. "#" .. txId
    if kind == "H" then
        self:PruneStalePartials()
        local total = tonumber(third) or 1
        if total < 1 or total > 120 then
            return
        end
        self._partials[key] = {
            sender = safeSender,
            title = rest or "",
            total = total,
            received = 0,
            parts = {},
            startedAt = ns.GetTimestamp and ns.GetTimestamp() or os.time(),
        }
    elseif kind == "D" then
        local st = self._partials[key]
        if not st then
            return
        end
        local idx = tonumber(third)
        if not idx or idx < 1 or idx > st.total then
            return
        end
        if not st.parts[idx] then
            st.parts[idx] = rest or ""
            st.received = st.received + 1
        end
        if st.received >= st.total then
            self._partials[key] = nil
            local encoded = table.concat(st.parts)
            local plaintext, err = ns.Codec.Decrypt(encoded)
            if not plaintext then
                if ns.Logger then
                    ns.Logger:Warn("ShareTransport", "Received share failed decrypt: " .. tostring(err))
                end
                return
            end
            local entry = self:CacheReceivedShare(st.sender, st.title, plaintext, "addon")
            local link = self:BuildChatLink(entry)
            local L = ns.L or {}
            ns.Print(string.format(L.SHARE_RECEIVED_CHAT or "Received note from %s: %s (click to import)",
                st.sender, link))
            if ns.EventBus then
                ns.EventBus:Emit("SHARE_RECEIVED", entry)
            end
        end
    end
end

--------------------------------------------------------------------------------
-- Incoming: Chat Filter (Turns pasted !WN1!...! in chat into clickable link!)
--------------------------------------------------------------------------------
-- Chat filter that replaces pasted !WN1!...! share strings with clickable local hyperlinks.
function ShareTransport:FilterChatMessage(msg, sender)
    local SG = ns.SecretGuard
    local safeMsg = SG and SG.SafeString(msg, nil, "ChatFilter.msg")
    if not safeMsg or not safeMsg:find("!WN1!", 1, true) then
        return false
    end
    local safeSender = SG and SG.SafeString(sender, "Unknown", "ChatFilter.sender") or "Unknown"

    local replaced = false
    local newMsg = safeMsg:gsub("(!WN1![A-Za-z0-9+/=]+!)", function(token)
        local plain, err = ns.Codec.Decrypt(token)
        if not plain then
            return token
        end
        -- Use first non-empty line (truncated) as preview title
        local firstLine = plain:match("([^\r\n]+)") or ""
        firstLine = ns.Codec.StripWowEscapes(firstLine)
        if #firstLine > 24 then
            firstLine = firstLine:sub(1, 24) .. "..."
        end
        local entry = self:CacheReceivedShare(safeSender, firstLine, plain, "chat")
        replaced = true
        return self:BuildChatLink(entry)
    end)

    if replaced then
        return false, newMsg
    end
    return false
end

--------------------------------------------------------------------------------
-- Click Handler for |Haddon:wownote:<id>|h Hyperlinks (Zero-Taint)
--------------------------------------------------------------------------------
-- Handle SetItemRef clicks on |Haddon:wownote:<id>|h links and open the receive preview dialog.
function ShareTransport:OnHyperlinkClick(link)
    if type(link) ~= "string" then
        return false
    end
    local idStr = link:match("^addon:wownote:(%d+)$")
    if not idStr then
        return false
    end
    local entry = self:GetCachedShare(tonumber(idStr))
    if not entry then
        local L = ns.L or {}
        ns.Print(L.SHARE_LINK_EXPIRED or "This shared note link has expired.")
        return true
    end
    if ns.Dialogs and ns.Dialogs.ShowReceiveShareDialog then
        ns.Dialogs:ShowReceiveShareDialog(entry)
    end
    return true
end

--------------------------------------------------------------------------------
-- Init: Register Prefix, Addon Event, Chat Filters, and SetItemRef Hook
--------------------------------------------------------------------------------
-- Register the addon message prefix, event listener, chat filters, and SetItemRef hook.
function ShareTransport:Init()
    if self._initialized then
        return
    end
    self._initialized = true

    if _G.C_ChatInfo and type(_G.C_ChatInfo.RegisterAddonMessagePrefix) == "function" then
        pcall(_G.C_ChatInfo.RegisterAddonMessagePrefix, self.PREFIX)
    end

    if _G.CreateFrame then
        local f = _G.CreateFrame("Frame")
        f:RegisterEvent("CHAT_MSG_ADDON")
        f:SetScript("OnEvent", function(_, event, prefix, msg, channel, sender)
            if event == "CHAT_MSG_ADDON" then
                ns.SafeCall("ShareTransport:AddonMsg", self.OnAddonMessage, self, prefix, msg, channel, sender)
            end
        end)
        self._eventFrame = f
    end

    if type(_G.ChatFrame_AddMessageEventFilter) == "function" then
        local filterFn = function(_, _, msg, sender, ...)
            local ok, block, newMsg = ns.SafeCall("ShareTransport:ChatFilter", self.FilterChatMessage, self, msg, sender)
            if ok and newMsg then
                return false, newMsg, sender, ...
            end
            return false
        end
        for i = 1, #CHAT_EVENTS do
            pcall(_G.ChatFrame_AddMessageEventFilter, CHAT_EVENTS[i], filterFn)
        end
    end

    if type(_G.hooksecurefunc) == "function" and type(_G.SetItemRef) == "function" then
        _G.hooksecurefunc("SetItemRef", function(link)
            ns.SafeCall("ShareTransport:SetItemRef", self.OnHyperlinkClick, self, link)
        end)
    end

    if ns.Logger then
        ns.Logger:Info("ShareTransport", "Initialized addon transport & chat link filter")
    end
end

ns.ShareTransport = ShareTransport
return ShareTransport
