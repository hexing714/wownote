local addonName, ns = ...
if type(ns) ~= "table" then
    ns = {}
end

ns.ADDON_NAME = addonName or "wownote"
ns.VERSION = "1.0.0"
ns.INTERFACE_TARGET = 16001
ns.SCHEMA_VERSION = 1

-- Limits from detailed design
ns.MAX_TEXT_LENGTH = 16000
ns.MAX_CHECKLIST_ITEMS = 200
ns.MAX_UNDO_HISTORY = 20
ns.RECENT_ENTITY_CAPACITY = 15
ns.DIAG_LOG_CAPACITY = 500
ns.ERROR_LOG_CAPACITY = 50

-- Runtime diagnostics counters
ns.errorCount = 0
ns.sessionStartTime = time and time() or os.time()

-- Global reference for Bindings.xml and /run debugging
if _G then
    _G.WowNote = ns
end

--------------------------------------------------------------------------------
-- Utility Helpers (Lua 5.1 safe)
--------------------------------------------------------------------------------
-- Return the current Unix timestamp in seconds.
function ns.GetTimestamp()
    if time then
        return time()
    end
    return os.time()
end

-- Format a Unix timestamp as HH:MM:SS.
function ns.FormatTime(ts)
    if not ts then
        return "--:--:--"
    end
    if date then
        return date("%H:%M:%S", ts)
    end
    return os.date("%H:%M:%S", ts)
end

-- Format a Unix timestamp as YYYY-MM-DD HH:MM:SS.
function ns.FormatDateTime(ts)
    if not ts then
        return "----/--/-- --:--:--"
    end
    if date then
        return date("%Y-%m-%d %H:%M:%S", ts)
    end
    return os.date("%Y-%m-%d %H:%M:%S", ts)
end

-- Strip leading and trailing whitespace from a string.
function ns.Trim(str)
    if type(str) ~= "string" then
        return ""
    end
    return (str:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Escape Lua pattern metacharacters in a string for literal matching.
function ns.EscapePattern(str)
    if type(str) ~= "string" then
        return ""
    end
    return (str:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"))
end

-- Recursively deep-copy a table while handling cyclic references.
function ns.DeepCopy(orig, seen)
    if type(orig) ~= "table" then
        return orig
    end
    seen = seen or {}
    if seen[orig] then
        return seen[orig]
    end
    local copy = {}
    seen[orig] = copy
    for k, v in pairs(orig) do
        copy[ns.DeepCopy(k, seen)] = ns.DeepCopy(v, seen)
    end
    return copy
end

-- Capture a formatted call stack trace using WoW debugstack or standard debug.traceback.
function ns.GetStackTrace(level)
    if debugstack then
        return debugstack((level or 2), 12, 6)
    end
    if debug and debug.traceback then
        return debug.traceback("", (level or 2))
    end
    return "(stack unavailable)"
end

-- Print a prefixed message to the default chat frame or stdout.
function ns.Print(msg)
    local prefix = "|cff4fc3f7[wownote]|r "
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage(prefix .. tostring(msg))
    elseif print then
        print("[wownote] " .. tostring(msg))
    end
end

--------------------------------------------------------------------------------
-- SafeCall: zero-allocation fast-path xpcall wrapper (Lua 5.1 compatible)
--------------------------------------------------------------------------------
local unpackFn = unpack or table.unpack
local _scBusy = false
local _scFn = nil
local _scArgCount = 0
local _scA1, _scA2, _scA3, _scA4
local _scExtra = nil
local _scStack = nil

-- Error handler for xpcall that captures the current stack trace.
local function _scErrHandler(err)
    _scStack = ns.GetStackTrace(3)
    return tostring(err)
end

-- Zero-allocation trampoline that invokes the pending SafeCall target function.
local function _scTrampoline()
    local fn = _scFn
    local n = _scArgCount
    if n == 0 then
        return fn()
    elseif n == 1 then
        return fn(_scA1)
    elseif n == 2 then
        return fn(_scA1, _scA2)
    elseif n == 3 then
        return fn(_scA1, _scA2, _scA3)
    elseif n == 4 then
        return fn(_scA1, _scA2, _scA3, _scA4)
    else
        return fn(unpackFn(_scExtra, 1, n))
    end
end

-- Record a captured SafeCall error in the logger and notify listeners.
local function _reportSafeCallError(context, errMsgRaw, stack)
    ns.errorCount = (ns.errorCount or 0) + 1
    local errMsg = string.format("[%s] %s", tostring(context or "unknown"), tostring(errMsgRaw))
    if ns.Logger and ns.Logger.Error then
        ns.Logger:Error("SafeCall", errMsg, stack)
    else
        ns.Print("|cffff5252ERROR:|r " .. errMsg)
    end
    if ns.EventBus and ns.EventBus:HasListeners("ERROR_CAPTURED") then
        ns.EventBus:Emit("ERROR_CAPTURED", errMsg, stack)
    end
end

-- Execute a function under xpcall with zero-allocation fast path and structured error capture.
function ns.SafeCall(context, fn, a1, a2, a3, a4, ...)
    if type(fn) ~= "function" then
        return false, "not a function"
    end
    local argCount = select("#", a1, a2, a3, a4, ...)
    -- select("#", ...) counts trailing nils passed as explicit args; adjust by actual varargs
    -- Actually, use select("#", ...) directly from caller via wrapper-free fast check:
    if not _scBusy then
        _scBusy = true
        _scFn = fn
        _scStack = nil
        if select("#", ...) == 0 then
            if a4 ~= nil then
                _scArgCount = 4
                _scA1, _scA2, _scA3, _scA4 = a1, a2, a3, a4
            elseif a3 ~= nil then
                _scArgCount = 3
                _scA1, _scA2, _scA3 = a1, a2, a3
            elseif a2 ~= nil then
                _scArgCount = 2
                _scA1, _scA2 = a1, a2
            elseif a1 ~= nil then
                _scArgCount = 1
                _scA1 = a1
            else
                _scArgCount = 0
            end
        else
            _scExtra = { a1, a2, a3, a4, ... }
            _scArgCount = 4 + select("#", ...)
        end

        local ok, r1, r2, r3, r4 = xpcall(_scTrampoline, _scErrHandler)
        local stack = _scStack
        _scFn, _scA1, _scA2, _scA3, _scA4, _scExtra, _scStack = nil, nil, nil, nil, nil, nil, nil
        _scBusy = false

        if not ok then
            _reportSafeCallError(context, r1, stack)
            return false, r1
        end
        return true, r1, r2, r3, r4
    end

    -- Re-entrant fallback
    local args = { a1, a2, a3, a4, ... }
    local reStack
    local ok, r1, r2, r3, r4 = xpcall(function()
        return fn(unpackFn(args, 1, argCount))
    end, function(err)
        reStack = ns.GetStackTrace(3)
        return tostring(err)
    end)

    if not ok then
        _reportSafeCallError(context, r1, reStack)
        return false, r1
    end
    return true, r1, r2, r3, r4
end

--------------------------------------------------------------------------------
-- Debounce: Event-driven timer without OnUpdate polling (zero-alloc per trigger)
--------------------------------------------------------------------------------
-- Create a debounced wrapper around a callback using C_Timer without OnUpdate polling.
function ns.Debounce(delaySec, fn)
    local token = 0
    local firedToken = 0
    local activeTimer = nil
    local lastA1, lastA2, lastA3 = nil, nil, nil
    local lastArgCount = 0

    -- Execute the debounced callback if no newer trigger has superseded it.
    local function runDebounced()
        if firedToken ~= token then
            return
        end
        activeTimer = nil
        local a1, a2, a3, n = lastA1, lastA2, lastA3, lastArgCount
        lastA1, lastA2, lastA3 = nil, nil, nil
        if n == 0 then
            ns.SafeCall("Debounce", fn)
        elseif n == 1 then
            ns.SafeCall("Debounce", fn, a1)
        elseif n == 2 then
            ns.SafeCall("Debounce", fn, a1, a2)
        else
            ns.SafeCall("Debounce", fn, a1, a2, a3)
        end
    end

    return function(a1, a2, a3)
        token = token + 1
        firedToken = token
        lastA1, lastA2, lastA3 = a1, a2, a3
        if a3 ~= nil then
            lastArgCount = 3
        elseif a2 ~= nil then
            lastArgCount = 2
        elseif a1 ~= nil then
            lastArgCount = 1
        else
            lastArgCount = 0
        end

        if activeTimer and activeTimer.Cancel then
            pcall(activeTimer.Cancel, activeTimer)
            activeTimer = nil
        end

        if C_Timer and C_Timer.NewTimer then
            activeTimer = C_Timer.NewTimer(delaySec, runDebounced)
        elseif C_Timer and C_Timer.After then
            C_Timer.After(delaySec, runDebounced)
        else
            runDebounced()
        end
    end
end

--------------------------------------------------------------------------------
-- EventBus: Lightweight internal pub/sub (copy-on-write, zero-alloc Emit)
--------------------------------------------------------------------------------
local EventBus = {}
EventBus._listeners = {}
EventBus._emitting = {}

-- Check whether any listeners are registered for the given event name.
function EventBus:HasListeners(event)
    local list = self._listeners[event]
    return list ~= nil and #list > 0
end

-- Subscribe a listener function (and optional owner) to an internal event.
function EventBus:Register(event, fn, owner)
    if type(event) ~= "string" or type(fn) ~= "function" then
        return
    end
    local list = self._listeners[event]
    if not list then
        list = {}
        self._listeners[event] = list
    elseif self._emitting[event] then
        -- Copy-on-write only if mutated while emitting
        local copy = {}
        for i = 1, #list do copy[i] = list[i] end
        list = copy
        self._listeners[event] = list
    end
    for i = 1, #list do
        if list[i].fn == fn and list[i].owner == owner then
            return
        end
    end
    list[#list + 1] = { fn = fn, owner = owner }
end

-- Unsubscribe a listener function from an internal event.
function EventBus:Unregister(event, fn)
    local list = self._listeners[event]
    if not list then
        return
    end
    if self._emitting[event] then
        local copy = {}
        for i = 1, #list do copy[i] = list[i] end
        list = copy
        self._listeners[event] = list
    end
    for i = #list, 1, -1 do
        if list[i].fn == fn then
            table.remove(list, i)
        end
    end
end

-- Dispatch an internal event to all registered listeners safely.
function EventBus:Emit(event, a1, a2, a3)
    local list = self._listeners[event]
    if not list or #list == 0 then
        return
    end
    local prevEmitting = self._emitting[event]
    self._emitting[event] = true
    for i = 1, #list do
        local entry = list[i]
        if entry.owner then
            ns.SafeCall("EventBus:" .. event, entry.fn, entry.owner, a1, a2, a3)
        else
            ns.SafeCall("EventBus:" .. event, entry.fn, a1, a2, a3)
        end
    end
    self._emitting[event] = prevEmitting
end

-- Remove all registered listeners from the event bus.
function EventBus:Clear()
    self._listeners = {}
    self._emitting = {}
end

ns.EventBus = EventBus

--------------------------------------------------------------------------------
-- FramePool: Reusable UI widget pool (Zero frame leak, Zero OnUpdate)
--------------------------------------------------------------------------------
-- Create a reusable UI frame pool to avoid repeated frame creation and memory leaks.
function ns.CreateFramePool(createFn, resetFn)
    local pool = {
        _inactive = {},
        _active = {},
        _createFn = createFn,
        _resetFn = resetFn,
        _totalCreated = 0,
    }

    -- Acquire a pooled frame or create a new one if the inactive list is empty.
    function pool:Acquire(...)
        local obj = table.remove(self._inactive)
        if not obj then
            obj = self._createFn(...)
            self._totalCreated = self._totalCreated + 1
        end
        self._active[obj] = true
        if obj.Show then
            obj:Show()
        end
        return obj
    end

    -- Reset, hide, and return an active frame back to the pool.
    function pool:Release(obj)
        if not obj or not self._active[obj] then
            return
        end
        self._active[obj] = nil
        if self._resetFn then
            self._resetFn(obj)
        end
        if obj.Hide then
            obj:Hide()
        end
        if obj.ClearAllPoints then
            obj:ClearAllPoints()
        end
        self._inactive[#self._inactive + 1] = obj
    end

    -- Release all currently active frames back into the pool.
    function pool:ReleaseAll()
        local toRelease = {}
        for obj in pairs(self._active) do
            toRelease[#toRelease + 1] = obj
        end
        for i = 1, #toRelease do
            self:Release(toRelease[i])
        end
    end

    -- Return active count, inactive count, and total created count for the pool.
    function pool:GetStats()
        local activeCount = 0
        for _ in pairs(self._active) do
            activeCount = activeCount + 1
        end
        return activeCount, #self._inactive, self._totalCreated
    end

    return pool
end

return ns
