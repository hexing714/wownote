local _, ns = ...
if type(ns) ~= "table" then
    ns = _G and _G.WowNote or {}
end

local SecretGuard = {
    stats = {
        secretBlockedCount = 0,
        lastBlockedContext = nil,
        lastBlockedAt = nil,
    },
}

-- Record a blocked secret value access and update diagnostic statistics.
local function recordBlock(context)
    SecretGuard.stats.secretBlockedCount = SecretGuard.stats.secretBlockedCount + 1
    SecretGuard.stats.lastBlockedContext = context or "unknown"
    SecretGuard.stats.lastBlockedAt = ns.GetTimestamp and ns.GetTimestamp() or os.time()
    if ns.Logger and ns.Logger.Debug then
        ns.Logger:Debug("SecretGuard", "Blocked secret value in: " .. tostring(context or "unknown"))
    end
end

-- Check whether a value is a WoW Secret Value using issecretvalue.
function SecretGuard.IsSecret(val)
    if val == nil then
        return false
    end
    local fn = _G and _G.issecretvalue
    if type(fn) == "function" then
        local ok, res = pcall(fn, val)
        if ok and res then
            return true
        end
    end
    return false
end

-- Safely check whether the player is currently in combat lockdown.
function SecretGuard.InCombat()
    if _G and type(_G.InCombatLockdown) == "function" then
        local ok, res = pcall(_G.InCombatLockdown)
        if ok then
            return not not res
        end
    end
    return false
end

-- Internal helper to coerce and validate a string inside pcall.
local function _safeStringInner(val)
    local s = tostring(val)
    local _ = #s
    if s == "" then
        return ""
    end
    return s
end

-- Internal helper to coerce and validate a number inside pcall.
local function _safeNumberInner(val)
    if type(val) ~= "number" then
        return tonumber(val)
    end
    local _ = val + 0
    return val
end

-- Internal helper to coerce a value to boolean inside pcall.
local function _safeBoolInner(val)
    return not not val
end

-- Internal helper to index a table field inside pcall.
local function _safeIndexInner(tbl, key)
    return tbl[key]
end

-- Safely convert a value to string, returning fallback if nil or secret.
function SecretGuard.SafeString(val, fallback, context)
    if val == nil then
        return fallback, "nil"
    end
    if SecretGuard.IsSecret(val) then
        recordBlock(context)
        return fallback, "secret"
    end
    local ok, str = pcall(_safeStringInner, val)
    if not ok or type(str) ~= "string" or SecretGuard.IsSecret(str) then
        recordBlock(context)
        return fallback, "secret"
    end
    return str, nil
end

-- Safely convert a value to number, returning fallback if nil or secret.
function SecretGuard.SafeNumber(val, fallback, context)
    if val == nil then
        return fallback, "nil"
    end
    if SecretGuard.IsSecret(val) then
        recordBlock(context)
        return fallback, "secret"
    end
    local ok, num = pcall(_safeNumberInner, val)
    if not ok or type(num) ~= "number" or SecretGuard.IsSecret(num) then
        recordBlock(context)
        return fallback, "secret"
    end
    return num, nil
end

-- Safely convert a value to boolean, returning fallback if nil or secret.
function SecretGuard.SafeBool(val, fallback, context)
    if val == nil then
        return fallback, "nil"
    end
    if SecretGuard.IsSecret(val) then
        recordBlock(context)
        return fallback, "secret"
    end
    local ok, b = pcall(_safeBoolInner, val)
    if not ok then
        recordBlock(context)
        return fallback, "secret"
    end
    return b, nil
end

-- Safely read a table field while guarding against secret tables or values.
function SecretGuard.SafeTableField(tbl, key, context)
    if type(tbl) ~= "table" then
        return nil, "not_table"
    end
    if SecretGuard.IsSecret(tbl) then
        recordBlock(context)
        return nil, "secret"
    end
    local ok, val = pcall(_safeIndexInner, tbl, key)
    if not ok then
        recordBlock(context)
        return nil, "error"
    end
    if SecretGuard.IsSecret(val) then
        recordBlock(context)
        return nil, "secret"
    end
    return val, nil
end

-- Invoke a WoW API function under pcall and reject any secret return values.
function SecretGuard.SafeCall(context, fn, ...)
    if type(fn) ~= "function" then
        return false, "not_function"
    end
    local ok, r1, r2, r3, r4 = pcall(fn, ...)
    if not ok then
        if ns.Logger and ns.Logger.Debug then
            ns.Logger:Debug("SecretGuard", string.format("API call failed (%s): %s", tostring(context), tostring(r1)))
        end
        return false, "error"
    end
    if SecretGuard.IsSecret(r1) or SecretGuard.IsSecret(r2) or SecretGuard.IsSecret(r3) or SecretGuard.IsSecret(r4) then
        recordBlock(context)
        return false, "secret"
    end
    return true, r1, r2, r3, r4
end

-- Reset secret value blocking statistics counters.
function SecretGuard.ResetStats()
    SecretGuard.stats.secretBlockedCount = 0
    SecretGuard.stats.lastBlockedContext = nil
    SecretGuard.stats.lastBlockedAt = nil
end

ns.SecretGuard = SecretGuard
return SecretGuard
