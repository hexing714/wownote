local _, ns = ...
if type(ns) ~= "table" then
    ns = _G and _G.WowNote or {}
end

local SelfTest = {}

-- Run in-game API availability and core module self-tests and return a structured report.
function SelfTest:Run()
    local results = {}
    local passed, failed, warned = 0, 0, 0

    -- Record an individual self-test check result and update summary counters.
    local function record(name, status, detail)
        results[#results + 1] = {
            name = name,
            status = status, -- "PASS" | "FAIL" | "WARN"
            detail = detail or "",
        }
        if status == "PASS" then
            passed = passed + 1
        elseif status == "WARN" then
            warned = warned + 1
        else
            failed = failed + 1
        end
    end

    -- Verify whether a WoW global or namespace API symbol is available.
    local function checkAPI(label, obj, field)
        local target = obj
        if field then
            target = (type(obj) == "table") and obj[field] or nil
        end
        if target ~= nil then
            record("API:" .. label, "PASS", "available (" .. type(target) .. ")")
        else
            record("API:" .. label, "WARN", "missing in current client")
        end
    end

    -- 1. WoW 1.60.1 Modern API Availability Checks
    checkAPI("C_Map.GetBestMapForUnit", _G.C_Map, "GetBestMapForUnit")
    checkAPI("C_Map.GetPlayerMapPosition", _G.C_Map, "GetPlayerMapPosition")
    checkAPI("C_Map.GetUserWaypoint", _G.C_Map, "GetUserWaypoint")
    checkAPI("C_UnitAuras.GetAuraDataByIndex", _G.C_UnitAuras, "GetAuraDataByIndex")
    checkAPI("C_Spell.GetSpellInfo", _G.C_Spell, "GetSpellInfo")
    checkAPI("C_QuestLog.GetNumQuestLogEntries", _G.C_QuestLog, "GetNumQuestLogEntries")
    checkAPI("C_QuestLog.GetInfo", _G.C_QuestLog, "GetInfo")
    checkAPI("C_Item.GetItemInfo", _G.C_Item, "GetItemInfo")
    checkAPI("C_Container", _G, "C_Container")
    checkAPI("TooltipDataProcessor.AddTooltipPostCall", _G.TooltipDataProcessor, "AddTooltipPostCall")
    checkAPI("hooksecurefunc", _G, "hooksecurefunc")
    checkAPI("issecretvalue", _G, "issecretvalue")

    -- 2. SecretGuard Verification
    if ns.SecretGuard then
        local s1, err1 = ns.SecretGuard.SafeString("Hello", nil, "SelfTest")
        if s1 == "Hello" and err1 == nil then
            record("SecretGuard.SafeString(normal)", "PASS", "ok")
        else
            record("SecretGuard.SafeString(normal)", "FAIL", "unexpected result")
        end

        local s2, err2 = ns.SecretGuard.SafeString(nil, "fb", "SelfTest")
        if s2 == "fb" and err2 == "nil" then
            record("SecretGuard.SafeString(nil)", "PASS", "ok")
        else
            record("SecretGuard.SafeString(nil)", "FAIL", "unexpected result")
        end
    else
        record("SecretGuard", "FAIL", "module not loaded")
    end

    -- 3. RingBuffer Verification
    if ns.RingBuffer then
        local rb = ns.RingBuffer.New(3)
        rb:Push("a")
        rb:Push("b")
        rb:Push("c")
        rb:Push("d")
        if rb:Count() == 3 and rb:Get(1) == "b" and rb:GetNewest(1) == "d" then
            record("RingBuffer", "PASS", "capacity wrap & order verified")
        else
            record("RingBuffer", "FAIL", "unexpected wrap behavior")
        end
    else
        record("RingBuffer", "FAIL", "module not loaded")
    end

    -- 4. Isolated NoteManager Round-Trip (non-destructive to real SavedVariables)
    if ns.NoteManager and ns.Storage then
        local ok, err = pcall(function()
            local dummyStorage = setmetatable({}, { __index = ns.Storage })
            dummyStorage:Init({}, {})
            local nm = ns.NoteManager:CreateInstance(dummyStorage)
            local p = nm:CreatePage({ title = "SelfTestPage", mode = "text" })
            nm:UpdateText(p.id, "[x] Task A\n[ ] Task B", true)
            nm:ConvertMode(p.id, "checklist")
            assert(#p.items == 2 and p.items[1].checked == true and p.items[2].checked == false, "convert to checklist failed")
            nm:ConvertMode(p.id, "text")
            assert(p.text == "[x] Task A\n[ ] Task B", "convert back to text failed")
            nm:Undo(p.id)
            assert(p.mode == "checklist", "undo failed")
        end)
        if ok then
            record("NoteManager.RoundTrip", "PASS", "CRUD, conversion & undo verified")
        else
            record("NoteManager.RoundTrip", "FAIL", tostring(err))
        end
    else
        record("NoteManager", "FAIL", "module not loaded")
    end

    -- 5. Live ContextProvider / MapCapture Safe Probe
    if ns.ContextProvider then
        local ok, loc, reason = pcall(function()
            return ns.ContextProvider:GetCurrentLocation()
        end)
        if ok then
            if loc then
                record("ContextProvider.Location", "PASS", loc.display or "ok")
            else
                record("ContextProvider.Location", "WARN", "no location (" .. tostring(reason) .. ")")
            end
        else
            record("ContextProvider.Location", "FAIL", tostring(loc))
        end
    end

    -- Build summary text
    local lines = {}
    lines[#lines + 1] = string.format("Self-Test Summary: %d PASS, %d WARN, %d FAIL", passed, warned, failed)
    for i = 1, #results do
        local r = results[i]
        lines[#lines + 1] = string.format("  [%s] %s - %s", r.status, r.name, r.detail)
    end
    local report = table.concat(lines, "\n")

    if ns.Logger then
        ns.Logger:SetLastSelfTestReport(report)
        ns.Logger:Info("SelfTest", string.format("Completed: %d PASS, %d WARN, %d FAIL", passed, warned, failed))
    end

    return {
        passed = passed,
        warned = warned,
        failed = failed,
        results = results,
        report = report,
    }
end

ns.SelfTest = SelfTest
return SelfTest
