local _, ns = ...
if type(ns) ~= "table" then
    ns = _G and _G.WowNote or {}
end

local RingBuffer = ns.RingBuffer

local LEVELS = {
    ERROR = 1,
    WARN  = 2,
    INFO  = 3,
    DEBUG = 4,
    TRACE = 5,
}

local LEVEL_NAMES = {
    [1] = "ERROR",
    [2] = "WARN",
    [3] = "INFO",
    [4] = "DEBUG",
    [5] = "TRACE",
}

local LEVEL_COLORS = {
    ERROR = "|cffff5252",
    WARN  = "|cffffb74d",
    INFO  = "|cff81c784",
    DEBUG = "|cff4fc3f7",
    TRACE = "|cffb0bec5",
}

local Logger = {
    LEVELS = LEVELS,
    LEVEL_NAMES = LEVEL_NAMES,
    _level = LEVELS.INFO,
    _debugMode = false,
    _seq = 0,
    _buffer = RingBuffer and RingBuffer.New(ns.DIAG_LOG_CAPACITY or 500) or nil,
    _errorBuffer = RingBuffer and RingBuffer.New(ns.ERROR_LOG_CAPACITY or 50) or nil,
    _lastSelfTestReport = nil,
}

-- Set the active logging verbosity level and persist it to settings.
function Logger:SetLevel(levelName)
    local upper = type(levelName) == "string" and levelName:upper() or "INFO"
    local num = LEVELS[upper]
    if num then
        self._level = num
        self._debugMode = (num >= LEVELS.DEBUG)
        if ns.Storage and ns.Storage.SetSetting then
            ns.Storage:SetSetting("logLevel", upper, true)
        end
    end
end

-- Return the current logging level name (e.g., "INFO", "DEBUG").
function Logger:GetLevelName()
    return LEVEL_NAMES[self._level] or "INFO"
end

-- Return whether verbose debug mode is currently enabled.
function Logger:IsDebugMode()
    return self._debugMode
end

-- Toggle verbose debug mode, updating log level and emitting DEBUG_MODE_CHANGED.
function Logger:SetDebugMode(enabled)
    self._debugMode = not not enabled
    if self._debugMode then
        self._level = LEVELS.DEBUG
        if ns.Storage and ns.Storage.SetSetting then
            ns.Storage:SetSetting("logLevel", "DEBUG", true)
        end
        self:Info("Logger", "Debug mode enabled (level=DEBUG)")
    else
        self._level = LEVELS.INFO
        if ns.Storage and ns.Storage.SetSetting then
            ns.Storage:SetSetting("logLevel", "INFO", true)
        end
        self:Info("Logger", "Debug mode disabled (level=INFO)")
    end
    if ns.EventBus then
        ns.EventBus:Emit("DEBUG_MODE_CHANGED", self._debugMode)
    end
end

-- Record a log entry into the diagnostic ring buffer and error buffer if applicable.
function Logger:Log(levelName, moduleName, message, stack)
    local upper = type(levelName) == "string" and levelName:upper() or "INFO"
    local num = LEVELS[upper] or LEVELS.INFO
    if num > self._level and num > LEVELS.WARN then
        return
    end

    self._seq = self._seq + 1
    local ts = ns.GetTimestamp and ns.GetTimestamp() or os.time()
    local inCombat = ns.SecretGuard and ns.SecretGuard.InCombat() or false

    local entry = {
        seq = self._seq,
        time = ts,
        timeStr = ns.FormatTime and ns.FormatTime(ts) or "",
        level = upper,
        module = tostring(moduleName or "Core"),
        message = tostring(message or ""),
        stack = stack and tostring(stack) or nil,
        inCombat = inCombat,
    }

    if self._buffer then
        self._buffer:Push(entry)
    end
    if num <= LEVELS.WARN and self._errorBuffer then
        self._errorBuffer:Push(entry)
    end

    -- Print ERRORs to chat immediately so user knows to copy debug dump
    if num == LEVELS.ERROR then
        ns.Print(string.format("%s[ERROR][%s]|r %s", LEVEL_COLORS.ERROR, entry.module, entry.message))
        self:PersistToDB()
    elseif self._debugMode and num == LEVELS.WARN then
        ns.Print(string.format("%s[WARN][%s]|r %s", LEVEL_COLORS.WARN, entry.module, entry.message))
    end

    if ns.EventBus and ns.EventBus:HasListeners("LOG_ADDED") then
        ns.EventBus:Emit("LOG_ADDED", entry)
    end
end

-- Log an ERROR-level message with an optional stack trace.
function Logger:Error(moduleName, message, stack)
    self:Log("ERROR", moduleName, message, stack)
end

-- Log a WARN-level message with an optional stack trace.
function Logger:Warn(moduleName, message, stack)
    self:Log("WARN", moduleName, message, stack)
end

-- Log an INFO-level message.
function Logger:Info(moduleName, message)
    self:Log("INFO", moduleName, message)
end

-- Log a DEBUG-level message (visible when debug mode is enabled).
function Logger:Debug(moduleName, message)
    self:Log("DEBUG", moduleName, message)
end

-- Log a TRACE-level message for high-frequency diagnostics.
function Logger:Trace(moduleName, message)
    self:Log("TRACE", moduleName, message)
end

-- Return buffered log entries optionally filtered by maximum severity level.
function Logger:GetEntries(levelFilter)
    if not self._buffer then
        return {}
    end
    local all = self._buffer:ToArray()
    if not levelFilter or levelFilter == "ALL" then
        return all
    end
    local maxLevel = LEVELS[levelFilter:upper()] or LEVELS.TRACE
    local filtered = {}
    for i = 1, #all do
        local e = all[i]
        if (LEVELS[e.level] or 5) <= maxLevel then
            filtered[#filtered + 1] = e
        end
    end
    return filtered
end

-- Return all captured ERROR and WARN entries from the dedicated error buffer.
function Logger:GetErrors()
    if not self._errorBuffer then
        return {}
    end
    return self._errorBuffer:ToArray()
end

-- Clear both diagnostic and error ring buffers and reset the error counter.
function Logger:Clear()
    if self._buffer then
        self._buffer:Clear()
    end
    if self._errorBuffer then
        self._errorBuffer:Clear()
    end
    ns.errorCount = 0
    if ns.EventBus then
        ns.EventBus:Emit("LOG_CLEARED")
    end
end

-- Store the latest /wn test self-test output for inclusion in bug reports.
function Logger:SetLastSelfTestReport(reportText)
    self._lastSelfTestReport = reportText
end

-- Format a single log entry into a human-readable line with optional WoW color codes.
function Logger:FormatEntry(entry, includeColor)
    local combatTag = entry.inCombat and "[COMBAT]" or ""
    if includeColor then
        local color = LEVEL_COLORS[entry.level] or "|cffffffff"
        local line = string.format("|cff90a4ae[%s]|r %s[%s]|r%s [%s] %s",
            entry.timeStr or "", color, entry.level, combatTag, entry.module, entry.message)
        if entry.stack then
            line = line .. "\n|cffb0bec5" .. entry.stack .. "|r"
        end
        return line
    else
        local line = string.format("[%s] [%s]%s [%s] %s",
            entry.timeStr or "", entry.level, combatTag, entry.module, entry.message)
        if entry.stack then
            line = line .. "\n  Stack:\n    " .. entry.stack:gsub("\n", "\n    ")
        end
        return line
    end
end

-- Build a structured, copy-pasteable Bug Report for players to send to developer
function Logger:ExportBugReport(maxLogs)
    local lines = {}
    -- Append a line to the bug report output buffer.
    local function add(s)
        lines[#lines + 1] = s
    end

    local buildVersion, buildNum, buildDate, tocVersion = "unknown", "unknown", "unknown", "unknown"
    if _G and type(_G.GetBuildInfo) == "function" then
        local ok, v, b, d, t = pcall(_G.GetBuildInfo)
        if ok then
            buildVersion = tostring(v or "unknown")
            buildNum = tostring(b or "unknown")
            buildDate = tostring(d or "unknown")
            tocVersion = tostring(t or "unknown")
        end
    end

    local locale = (_G and type(_G.GetLocale) == "function") and _G.GetLocale() or "unknown"
    local inCombat = ns.SecretGuard and ns.SecretGuard.InCombat() or false
    local sgStats = ns.SecretGuard and ns.SecretGuard.stats or {}
    local pageCount = 0
    if ns.NoteManager and ns.NoteManager.GetPageCount then
        pageCount = ns.NoteManager:GetPageCount()
    end

    add("=== wownote Diagnostic & Bug Report ===")
    add("GeneratedAt: " .. (ns.FormatDateTime and ns.FormatDateTime(ns.GetTimestamp()) or ""))
    add(string.format("AddonVersion: %s (Target Interface: %s)", tostring(ns.VERSION), tostring(ns.INTERFACE_TARGET)))
    add(string.format("WoWClient: %s (Build %s, Date %s, TOC %s)", buildVersion, buildNum, buildDate, tocVersion))
    add(string.format("Locale: %s | InCombat: %s | DebugMode: %s | LogLevel: %s",
        tostring(locale), tostring(inCombat), tostring(self._debugMode), self:GetLevelName()))
    add(string.format("ErrorCount: %d | SecretValueBlocks: %d (Last: %s) | Pages: %d",
        ns.errorCount or 0,
        sgStats.secretBlockedCount or 0,
        tostring(sgStats.lastBlockedContext or "none"),
        pageCount))

    if ns.Storage and ns.Storage.GetSettingsSummary then
        add("Settings: " .. ns.Storage:GetSettingsSummary())
    end

    if ns.GetMemorySummary then
        add("Memory: " .. ns.GetMemorySummary())
    end

    if self._lastSelfTestReport then
        add("")
        add("--- Last Self-Test (/wn test) ---")
        add(self._lastSelfTestReport)
    end

    local errs = self:GetErrors()
    add("")
    add(string.format("--- Captured Errors & Warnings (%d) ---", #errs))
    if #errs == 0 then
        add("(none)")
    else
        for i = 1, #errs do
            add(self:FormatEntry(errs[i], false))
        end
    end

    local logs = self:GetEntries("ALL")
    local limit = maxLogs or 120
    local startIdx = math.max(1, #logs - limit + 1)
    add("")
    add(string.format("--- Recent Logs (showing %d of %d) ---", #logs - startIdx + 1, #logs))
    if #logs == 0 then
        add("(none)")
    else
        for i = startIdx, #logs do
            add(self:FormatEntry(logs[i], false))
        end
    end

    -- Include previous session errors if any
    if _G and _G.WowNoteDB and type(_G.WowNoteDB.lastDiagLogs) == "table" and #_G.WowNoteDB.lastDiagLogs > 0 then
        local prev = _G.WowNoteDB.lastDiagLogs
        local prevStart = math.max(1, #prev - 29)
        add("")
        add(string.format("--- Previous Session Tail Logs (%d of %d) ---", #prev - prevStart + 1, #prev))
        for i = prevStart, #prev do
            add(tostring(prev[i]))
        end
    end

    add("=== End of Report ===")
    return table.concat(lines, "\n")
end

-- Persist the tail of recent diagnostic logs into SavedVariables for post-reload debugging.
function Logger:PersistToDB()
    if not (_G and type(_G.WowNoteDB) == "table") then
        return
    end
    local logs = self:GetEntries("ALL")
    local serialized = {}
    -- Keep last 80 log lines on disk to minimize SavedVariables memory footprint
    local startIdx = math.max(1, #logs - 79)
    for i = startIdx, #logs do
        serialized[#serialized + 1] = self:FormatEntry(logs[i], false)
    end
    _G.WowNoteDB.lastDiagLogs = serialized
end

ns.Logger = Logger
return Logger
