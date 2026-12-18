-- Automated Offline Unit Test Suite for wownote (WoW Forever 1.60.1)
-- Run with: lua tests/run_tests.lua

local MockWoW = dofile("tests/mock_wow_api.lua")
MockWoW.Install()

-- Load all addon modules in exact .toc order using WoW's (addonName, ns) varargs
local ns = {}
local modules = {
    "Core/Init.lua",
    "Locales/enUS.lua",
    "Locales/zhCN.lua",
    "Core/SecretGuard.lua",
    "Core/RingBuffer.lua",
    "Core/Logger.lua",
    "Core/Storage.lua",
    "Core/NoteManager.lua",
    "Core/Codec.lua",
    "Core/ShareTransport.lua",
    "Capture/ContextProvider.lua",
    "Capture/MapCapture.lua",
    "Capture/TooltipCapture.lua",
    "Capture/LinkHook.lua",
    "UI/Theme.lua",
    "UI/Dialogs.lua",
    "UI/Sidebar.lua",
    "UI/TextEditor.lua",
    "UI/ChecklistEditor.lua",
    "UI/QuickInsertBar.lua",
    "UI/MainFrame.lua",
    "UI/MinimapButton.lua",
    "Core/SelfTest.lua",
    "Core/Bootstrap.lua",
}

for i = 1, #modules do
    local chunk, err = loadfile(modules[i])
    if not chunk then
        error("Failed to compile " .. modules[i] .. ": " .. tostring(err))
    end
    chunk("wownote", ns)
end

--------------------------------------------------------------------------------
-- Minimal Test Harness
--------------------------------------------------------------------------------
local passed, failed = 0, 0
local failures = {}

-- Assert that actual equals expected, raising a formatted error on mismatch.
local function assertEq(actual, expected, msg)
    if actual ~= expected then
        error(string.format("%s: expected [%s], got [%s]", msg or "assertEq", tostring(expected), tostring(actual)), 2)
    end
end

-- Assert that a condition is truthy.
local function assertTrue(cond, msg)
    if not cond then
        error(msg or "expected truthy value", 2)
    end
end

-- Assert that a condition is falsy.
local function assertFalse(cond, msg)
    if cond then
        error(msg or "expected falsy value", 2)
    end
end

-- Reset mock WoW state and execute a single isolated unit test case.
local function test(name, fn)
    MockWoW.Reset()
    ns.SecretGuard.ResetStats()
    ns.Logger:Clear()
    ns.Storage:Init({}, {})
    ns.NoteManager:Init(ns.Storage)
    ns.TooltipCapture:Init()
    ns.TooltipCapture:ClearRecent()
    ns.LinkHook:Init()

    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        print(string.format("[PASS] %s", name))
    else
        failed = failed + 1
        failures[#failures + 1] = { name = name, err = tostring(err) }
        print(string.format("[FAIL] %s -> %s", name, tostring(err)))
    end
end

--------------------------------------------------------------------------------
-- 1. RingBuffer Tests
--------------------------------------------------------------------------------
test("RingBuffer capacity wrap, order, and Find", function()
    local rb = ns.RingBuffer.New(3)
    assertEq(rb:Count(), 0)
    rb:Push("a")
    rb:Push("b")
    rb:Push("c")
    assertEq(rb:Count(), 3)
    assertEq(rb:Get(1), "a")
    assertEq(rb:GetNewest(1), "c")

    rb:Push("d")
    assertEq(rb:Count(), 3)
    assertEq(rb:Get(1), "b")
    assertEq(rb:Get(2), "c")
    assertEq(rb:Get(3), "d")
    assertEq(rb:GetNewest(1), "d")
    assertEq(rb:GetNewest(3), "b")

    local arr = rb:ToArray()
    assertEq(#arr, 3)
    assertEq(arr[1], "b")
    assertEq(arr[3], "d")

    local rev = rb:ToArrayNewestFirst()
    assertEq(rev[1], "d")
    assertEq(rev[3], "b")

    local found = rb:Find(function(x) return x == "c" end)
    assertEq(found, "c")

    rb:Clear()
    assertEq(rb:Count(), 0)
end)

--------------------------------------------------------------------------------
-- 2. SecretGuard Tests
--------------------------------------------------------------------------------
test("SecretGuard blocks secret values and tracks stats without Lua error", function()
    local s, err = ns.SecretGuard.SafeString("风剑", "fb", "test")
    assertEq(s, "风剑")
    assertEq(err, nil)

    local n, nErr = ns.SecretGuard.SafeNumber(42, 0, "test")
    assertEq(n, 42)
    assertEq(nErr, nil)

    local secret = MockWoW.MakeSecret("HiddenBoss")
    assertTrue(ns.SecretGuard.IsSecret(secret))

    local s2, err2 = ns.SecretGuard.SafeString(secret, "fallback", "UnitName")
    assertEq(s2, "fallback")
    assertEq(err2, "secret")
    assertEq(ns.SecretGuard.stats.secretBlockedCount, 1)
    assertEq(ns.SecretGuard.stats.lastBlockedContext, "UnitName")

    local okCall, resCall = ns.SecretGuard.SafeCall("SecretAPI", function() return secret end)
    assertFalse(okCall)
    assertEq(resCall, "secret")
    assertEq(ns.SecretGuard.stats.secretBlockedCount, 2)
end)

--------------------------------------------------------------------------------
-- 3. Logger & Debug Mode Bug Report Export Tests
--------------------------------------------------------------------------------
test("Logger debug mode, error buffer retention, and copyable bug report", function()
    ns.Logger:SetDebugMode(true)
    assertTrue(ns.Logger:IsDebugMode())
    assertEq(ns.Logger:GetLevelName(), "DEBUG")

    ns.Logger:Debug("TestMod", "verbose trace detail")
    ns.Logger:Error("TestMod", "simulated failure", "stack line 1\nstack line 2")

    local errs = ns.Logger:GetErrors()
    assertEq(#errs, 1)
    assertEq(errs[1].level, "ERROR")
    assertTrue(errs[1].stack:find("stack line 1", 1, true) ~= nil)

    local report = ns.Logger:ExportBugReport(50)
    assertTrue(report:find("=== wownote Diagnostic & Bug Report ===", 1, true) ~= nil)
    assertTrue(report:find("1.60.1", 1, true) ~= nil)
    assertTrue(report:find("simulated failure", 1, true) ~= nil)
    assertTrue(report:find("verbose trace detail", 1, true) ~= nil)

    -- Persist to DB
    _G.WowNoteDB = ns.Storage.db
    ns.Logger:PersistToDB()
    assertTrue(#_G.WowNoteDB.lastDiagLogs >= 2)
end)

--------------------------------------------------------------------------------
-- 4. NoteManager CRUD, Pinning, Scope, Search, Conversion, Undo
--------------------------------------------------------------------------------
test("NoteManager auto-init, CRUD, pinning, ordering, and scope switching", function()
    assertEq(ns.NoteManager:GetPageCount(), 1)
    local p1 = ns.NoteManager:GetActivePage()
    assertTrue(p1 ~= nil)

    MockWoW._now = 1766022100
    local p2 = ns.NoteManager:CreatePage({ title = "MC 攻略", mode = "text" })
    MockWoW._now = 1766022200
    local p3 = ns.NoteManager:CreatePage({ title = "日常清单", mode = "checklist" })
    assertEq(ns.NoteManager:GetPageCount(), 3)

    -- Default open mode: latest_created -> p3
    assertEq(ns.NoteManager:ResolveDefaultOpenPageId(), p3.id)

    -- Pin p1 -> should appear first in ordered list
    ns.NoteManager:TogglePin(p1.id)
    local ordered = ns.NoteManager:GetAllPagesOrdered()
    assertEq(ordered[1].id, p1.id)

    -- Switch p2 to character scope
    assertTrue(ns.NoteManager:SetPageScope(p2.id, "char"))
    local fetchedP2, scope = ns.NoteManager:GetPage(p2.id)
    assertEq(scope, "char")
    assertEq(fetchedP2.scope, "char")

    -- Duplicate p3
    local dup = ns.NoteManager:DuplicatePage(p3.id)
    assertTrue(dup ~= nil)
    assertEq(ns.NoteManager:GetPageCount(), 4)

    -- Delete pages down to 0 -> auto-creates a fresh page
    ns.NoteManager:DeletePage(p1.id)
    ns.NoteManager:DeletePage(p2.id)
    ns.NoteManager:DeletePage(p3.id)
    ns.NoteManager:DeletePage(dup.id)
    assertEq(ns.NoteManager:GetPageCount(), 1)
end)

test("NoteManager lossless Text <-> Checklist conversion and Undo stack", function()
    local p = ns.NoteManager:CreatePage({ title = "备战", mode = "text" })
    ns.NoteManager:UpdateText(p.id, "[x] 准备火抗药水\n[ ] 对话洛索斯\n普通行", true)

    assertTrue(ns.NoteManager:ConvertMode(p.id, "checklist"))
    assertEq(p.mode, "checklist")
    assertEq(#p.items, 3)
    assertTrue(p.items[1].checked)
    assertEq(p.items[1].text, "准备火抗药水")
    assertFalse(p.items[2].checked)
    assertEq(p.items[2].text, "对话洛索斯")
    assertFalse(p.items[3].checked)
    assertEq(p.items[3].text, "普通行")

    -- Convert back to text
    assertTrue(ns.NoteManager:ConvertMode(p.id, "text"))
    assertEq(p.mode, "text")
    assertEq(p.text, "[x] 准备火抗药水\n[ ] 对话洛索斯\n[ ] 普通行")

    -- Undo back to checklist
    assertTrue(ns.NoteManager:CanUndo(p.id))
    assertTrue(ns.NoteManager:Undo(p.id))
    assertEq(p.mode, "checklist")
    assertEq(#p.items, 3)
end)

test("NoteManager checklist batch ops, visibility filters, search, and lock", function()
    local p = ns.NoteManager:CreatePage({ title = "团本CD", mode = "checklist" })
    local i1 = ns.NoteManager:AddChecklistItem(p.id, "熔火之心", true)
    local i2 = ns.NoteManager:AddChecklistItem(p.id, "黑翼之巢", false)
    local i3 = ns.NoteManager:AddChecklistItem(p.id, "奥妮克希亚", true)

    local done, total = ns.NoteManager:GetChecklistProgress(p)
    assertEq(done, 2)
    assertEq(total, 3)

    -- Search matches checklist item text
    local hits = ns.NoteManager:SearchPages("黑翼")
    assertEq(#hits, 1)
    assertEq(hits[1].id, p.id)

    -- completedAtBottom puts unchecked first
    ns.Storage:SetSetting("completedAtBottom", true)
    local vis = ns.NoteManager:GetVisibleChecklistItems(p)
    assertEq(vis[1].id, i2.id)

    -- hideCompleted hides done items
    ns.Storage:SetSetting("hideCompleted", true)
    local vis2 = ns.NoteManager:GetVisibleChecklistItems(p)
    assertEq(#vis2, 1)
    assertEq(vis2[1].id, i2.id)

    -- UncheckAll
    ns.NoteManager:UncheckAllItems(p.id)
    local d2 = ns.NoteManager:GetChecklistProgress(p)
    assertEq(d2, 0)

    -- Lock prevents edits
    ns.NoteManager:ToggleLock(p.id)
    local okEdit, errEdit = ns.NoteManager:AddChecklistItem(p.id, "禁止写入", false)
    assertEq(okEdit, nil)
    assertEq(errEdit, "locked")
end)

--------------------------------------------------------------------------------
-- 5. ContextProvider & MapCapture Tests (including Combat Secret Values)
--------------------------------------------------------------------------------
test("ContextProvider captures units, auras, quests, party, and handles Secret Values", function()
    MockWoW._units["target"] = { name = "洛索斯·天痕", isPlayer = false }
    MockWoW._units["mouseover"] = { name = "阿尔萨斯", realm = "无限一区", isPlayer = true }

    local npc = ns.ContextProvider:GetUnitEntity("target")
    assertEq(npc.kind, "npc")
    assertEq(npc.name, "洛索斯·天痕")
    local npcStr = ns.ContextProvider:FormatEntity(npc, "plain")
    assertTrue(npcStr:find("[洛索斯·天痕]", 1, true) ~= nil)
    assertTrue(npcStr:find("42.1, 61.5", 1, true) ~= nil)

    ns.Storage:SetSetting("includeRealmName", true)
    local player = ns.ContextProvider:GetUnitEntity("mouseover")
    assertEq(player.kind, "player")
    assertEq(player.name, "阿尔萨斯-无限一区")
    assertEq(ns.ContextProvider:FormatEntity(player, "plain"), "阿尔萨斯-无限一区")

    -- Combat Secret Value on target
    MockWoW.SetInCombat(true)
    MockWoW._units["target"] = { name = MockWoW.MakeSecret("Boss"), isPlayer = false }
    local blockedNpc, blockedErr = ns.ContextProvider:GetUnitEntity("target")
    assertEq(blockedNpc, nil)
    assertEq(blockedErr, "secret")

    -- Auras with one normal and one secret aura
    MockWoW._auras["player"] = {
        HELPFUL = {
            { name = "奥术智慧", spellId = 133 },
            { name = MockWoW.MakeSecret("SecretBuff"), spellId = 999 },
        },
        HARMFUL = {},
    }
    local auras, secBlocked = ns.ContextProvider:GetUnitAuras("player")
    assertEq(#auras, 1)
    assertEq(auras[1].name, "奥术智慧")
    assertTrue(secBlocked)

    -- Quests (headers skipped)
    MockWoW._quests = {
        { title = "黑石山", isHeader = true },
        { title = "熔火之心的传送门", questID = 7848, level = 60, isHeader = false },
    }
    local quests = ns.ContextProvider:GetActiveQuests()
    assertEq(#quests, 1)
    assertEq(quests[1].name, "熔火之心的传送门")

    -- Instance location fallback (no coords)
    MockWoW._playerPos = nil
    local instLoc = ns.ContextProvider:GetCurrentLocation()
    assertTrue(instLoc ~= nil)
    assertEq(instLoc.x, nil)
    assertTrue(instLoc.display:find("黑石山", 1, true) ~= nil)
end)

test("MapCapture extracts UserWaypoint and WorldMap cursor coordinates", function()
    MockWoW._waypoint = { mapID = 1453, x = 0.552, y = 0.634 }
    local wp = ns.MapCapture:GetUserWaypoint()
    assertTrue(wp ~= nil)
    assertEq(wp.name, "暴风城")
    assertTrue(wp.display:find("55.2, 63.4", 1, true) ~= nil)

    MockWoW._worldMapShown = true
    MockWoW._worldMapID = 1428
    MockWoW._worldMapCursor = { x = 0.305, y = 0.778 }
    local cur = ns.MapCapture:GetWorldMapCursorCoords()
    assertTrue(cur ~= nil)
    assertTrue(cur.display:find("30.5, 77.8", 1, true) ~= nil)
end)

--------------------------------------------------------------------------------
-- 6. TooltipCapture & LinkHook Tests
--------------------------------------------------------------------------------
test("TooltipCapture caches hovered entities and maintains 15-item ring buffer", function()
    MockWoW.FireTooltip(_G.Enum.TooltipDataType.Item, {
        id = 19019,
        lines = { { leftText = "雷霆之怒，逐风者的祝福之剑" } },
    })
    local last = ns.TooltipCapture:GetLastHovered()
    assertTrue(last ~= nil)
    assertEq(last.kind, "item")
    assertEq(last.name, "雷霆之怒，逐风者的祝福之剑")

    -- Push 20 unique spells -> ring buffer caps at 15
    for i = 1, 20 do
        ns.TooltipCapture:RecordEntity({ kind = "spell", id = 1000 + i, name = "法术" .. i })
    end
    local recent = ns.TooltipCapture:GetRecentEntities()
    assertEq(#recent, 15)
    assertEq(recent[1].name, "法术20")
    assertEq(recent[15].name, "法术6")
end)

test("LinkHook intercepts Shift+Click only when wownote EditBox has focus and preserves cursor", function()
    local box = MockWoW.CreateMockFrame("EditBox")
    ns.LinkHook:RegisterEditBox(box, { multiline = true })
    box:SetText("需要材料: ")
    box:SetCursorPosition(#"需要材料: ")

    local itemLink = "|cffff8000|Hitem:19019::::::::60:::::::|h[风剑]|h|r"

    -- Not focused -> should NOT insert
    _G.ChatEdit_InsertLink(itemLink)
    assertEq(box:GetText(), "需要材料: ")

    -- Focused -> plain mode inserts [风剑]
    ns.Storage:SetSetting("insertFormat", "plain")
    box:SetFocus()
    _G.ChatEdit_InsertLink(itemLink)
    assertTrue(box:GetText():find("[风剑]", 1, true) ~= nil)

    -- Lose focus then quick insert -> restores focus & cursor
    box:ClearFocus()
    local okIns = ns.LinkHook:InsertTextAtCursor("x2", true)
    assertTrue(okIns)
    assertTrue(box:GetText():find("x2", 1, true) ~= nil)
end)

--------------------------------------------------------------------------------
-- 7. SelfTest & SafeCall Error Capture
--------------------------------------------------------------------------------
test("SelfTest passes all checks and SafeCall captures errors cleanly", function()
    local res = ns.SelfTest:Run()
    assertEq(res.failed, 0)
    assertTrue(res.passed >= 10)

    local ok, err = ns.SafeCall("IntentionalBug", function()
        error("boom_for_test")
    end)
    assertFalse(ok)
    assertTrue(tostring(err):find("boom_for_test", 1, true) ~= nil)
    assertTrue(ns.errorCount >= 1)
    assertTrue(#ns.Logger:GetErrors() >= 1)
end)

--------------------------------------------------------------------------------
-- 8. Limits, Undo Cap, UI Smoke Test & Slash Commands
--------------------------------------------------------------------------------
test("Limits (16k chars, 200 items, 20 undo snapshots) and UI/Slash smoke test", function()
    local p = ns.NoteManager:CreatePage({ title = "边界测试", mode = "text" })
    local huge = string.rep("A", 16500)
    local okT, statusT = ns.NoteManager:UpdateText(p.id, huge, true)
    assertTrue(okT)
    assertEq(statusT, "limit_reached")
    assertEq(#p.text, 16000)

    -- Undo cap at 20
    for i = 1, 25 do
        ns.NoteManager:UpdateText(p.id, "ver_" .. i, true)
    end
    local undoCount = 0
    while ns.NoteManager:Undo(p.id) do
        undoCount = undoCount + 1
    end
    assertEq(undoCount, 20)

    -- Checklist 200-item cap
    local pc = ns.NoteManager:CreatePage({ title = "清单上限", mode = "checklist" })
    for i = 1, 200 do
        local it = ns.NoteManager:AddChecklistItem(pc.id, "item_" .. i, false)
        assertTrue(it ~= nil)
    end
    local over, overErr = ns.NoteManager:AddChecklistItem(pc.id, "item_201", false)
    assertEq(over, nil)
    assertEq(overErr, "limit_reached")

    -- UI MainFrame + Dialogs + Slash commands smoke test
    ns:HandleSlashCommand("debug on")
    assertTrue(ns.Logger:IsDebugMode())
    ns:HandleSlashCommand("new 测试新页")
    assertEq(ns.NoteManager:GetActivePage().title, "测试新页")
    ns:HandleSlashCommand("test")
    ns:HandleSlashCommand("dump")
    ns:HandleSlashCommand("resetpos")
    ns:HandleSlashCommand("mem")
    ns:HandleSlashCommand("debug off")
    assertFalse(ns.Logger:IsDebugMode())
end)

--------------------------------------------------------------------------------
-- 9. Memory Optimization Verification
--------------------------------------------------------------------------------
test("Memory optimizations: dual-mode cleanup, undo trimming, and low-alloc hot paths", function()
    local p1 = ns.NoteManager:CreatePage({ title = "P1", mode = "text" })
    for i = 1, 15 do
        ns.NoteManager:UpdateText(p1.id, "line_" .. i, true)
    end
    -- Convert to checklist -> clears page.text
    ns.NoteManager:ConvertMode(p1.id, "checklist")
    assertEq(p1.text, "")
    assertTrue(#p1.items >= 1)

    -- Convert back to text -> clears page.items
    ns.NoteManager:ConvertMode(p1.id, "text")
    assertEq(#p1.items, 0)

    -- Switching to another page trims p1's inactive undo stack to 5
    local p2 = ns.NoteManager:CreatePage({ title = "P2", mode = "text" })
    ns.NoteManager:SetActivePage(p2.id)
    assertTrue(#ns.NoteManager._undoStacks[p1.id] <= 5)

    -- TooltipCapture fast-path dedupe preserves exact same entity table reference
    MockWoW.FireTooltip(_G.Enum.TooltipDataType.Item, {
        id = 19019,
        lines = { { leftText = "雷霆之怒，逐风者的祝福之剑" } },
    })
    local firstRef = ns.TooltipCapture:GetLastHovered()
    MockWoW.FireTooltip(_G.Enum.TooltipDataType.Item, {
        id = 19019,
        lines = { { leftText = "雷霆之怒，逐风者的祝福之剑" } },
    })
    assertEq(ns.TooltipCapture:GetLastHovered(), firstRef)

    -- Hot-path smoke & GC churn check: 1000 SafeCall + SecretGuard.SafeString + EventBus:Emit
    local noop = function(a, b) return a end
    ns.EventBus:Register("BENCH_EVT", noop)
    local gcSupported, beforeKB = pcall(collectgarbage, "count")
    if gcSupported then
        pcall(collectgarbage, "collect")
        _, beforeKB = pcall(collectgarbage, "count")
    end
    for i = 1, 1000 do
        ns.SafeCall("bench", noop, "x", "y")
        ns.SecretGuard.SafeString("normal_string", nil, "bench")
        ns.EventBus:Emit("BENCH_EVT", "x", "y")
    end
    if gcSupported then
        local _, afterKB = pcall(collectgarbage, "count")
        local deltaKB = afterKB - beforeKB
        assertTrue(deltaKB < 64, "excessive hot-path allocation: " .. tostring(deltaKB) .. " KB")
    end
    ns.EventBus:Unregister("BENCH_EVT", noop)

    local memSummary = ns.GetMemorySummary()
    assertTrue(memSummary:find("UndoSnapshots=", 1, true) ~= nil)
end)

--------------------------------------------------------------------------------
-- 10. Bug Fixes & New Features: Map Hook, Focus Recovery, Codec, TXT Export
--------------------------------------------------------------------------------
test("MapCapture hooks ScrollContainer without touching passive canvas (preserves right-click zoom)", function()
    ns.MapCapture._hooked = false
    ns.MapCapture:Init()
    local canvas = _G.WorldMapFrame:GetCanvas()
    assertEq(canvas._hooks["OnMouseUp"], nil, "canvas must NOT have OnMouseUp hook")
    assertTrue(_G.WorldMapFrame.ScrollContainer._hooks["OnMouseUp"] ~= nil, "ScrollContainer should be hooked")
end)

test("TextEditor recovers keyboard focus when another window (e.g. Bag search) holds focus", function()
    local bagSearchBox = MockWoW.CreateMockFrame("EditBox")
    bagSearchBox:SetFocus()
    _G.GetCurrentKeyBoardFocus = function()
        return bagSearchBox:HasFocus() and bagSearchBox or nil
    end

    local mf = ns.MainFrame:Create()
    mf:Show()
    local te = mf.textEditor
    -- Simulate user clicking back into TextEditor scroll area
    te.scroll._scripts["OnMouseUp"]()
    assertFalse(bagSearchBox:HasFocus(), "foreign editbox should lose focus")
    assertTrue(te.editBox:HasFocus(), "wownote editbox should regain focus")
    assertTrue(mf._raised, "main frame should raise to top")
    te.editBox:ClearFocus()
    mf:Hide()
    _G.GetCurrentKeyBoardFocus = nil
end)

test("Codec encrypt/decrypt round-trip, chat safety, tamper detection, and cursor insert", function()
    local sample = "熔火之心攻略\n需要 |cffff8000|Hitem:19019::::::::60:::::::|h[风剑]|h|r x1\n坐标 (42.1, 61.5)"
    local enc1 = ns.Codec.Encrypt(sample)
    local enc2 = ns.Codec.Encrypt(sample)

    assertTrue(enc1:sub(1, 5) == "!WN1!", "must have !WN1! prefix")
    assertTrue(enc1:sub(-1) == "!", "must end with !")
    assertFalse(enc1:find("|", 1, true) ~= nil, "encrypted string must not contain WoW pipe escape |")
    assertTrue(enc1 ~= enc2, "random salt should produce distinct ciphertexts")

    -- Decrypt with extra whitespace/newlines from chat copy
    local dec, err = ns.Codec.Decrypt("  " .. enc1:sub(1, 10) .. "\n" .. enc1:sub(11) .. "  ")
    assertEq(err, nil)
    assertEq(dec, sample)

    -- Tampered payload rejected by Adler-32 checksum
    local mid = math.floor(#enc1 / 2)
    local flippedChar = (enc1:sub(mid, mid) == "A") and "B" or "A"
    local tampered = enc1:sub(1, mid - 1) .. flippedChar .. enc1:sub(mid + 1)
    local badDec, badErr = ns.Codec.Decrypt(tampered)
    assertEq(badDec, nil)
    assertTrue(badErr ~= nil)

    -- Invalid prefix rejected
    local _, fmtErr = ns.Codec.Decrypt("not_a_share_string")
    assertEq(fmtErr, "invalid_format")

    -- Insert decrypted text at saved cursor position via LinkHook
    local box = MockWoW.CreateMockFrame("EditBox")
    ns.LinkHook:RegisterEditBox(box, { multiline = true })
    box:SetText("开头[]结尾")
    box:SetCursorPosition(#"开头[")
    box:SetFocus()
    box:ClearFocus() -- simulates opening Import dialog

    local okIns = ns.LinkHook:InsertTextAtCursor(dec, true)
    assertTrue(okIns)
    assertTrue(box:GetText():find("开头[熔火之心攻略", 1, true) ~= nil)
end)

test("ExportTxt exports current page or all pages cleanly and saves note.txt cache", function()
    local p1 = ns.NoteManager:CreatePage({ title = "第一页", mode = "text" })
    ns.NoteManager:UpdateText(p1.id, "准备 |cffff8000|Hitem:19019::::::::60:::::::|h[风剑]|h|r", false)
    local p2 = ns.NoteManager:CreatePage({ title = "第二页", mode = "checklist" })
    ns.NoteManager:AddChecklistItem(p2.id, "打完MC", true)
    ns.NoteManager:SetActivePage(p1.id)

    -- Temporarily hide io so we test WoW sandbox SavedVariables path
    local origIO = _G.io
    _G.io = nil
    local txtPage, modePage, fname = ns.Codec.ExportTxt("page", "note.txt")
    assertEq(modePage, "saved_vars")
    assertEq(fname, "note.txt")
    assertTrue(txtPage:find("# 第一页", 1, true) ~= nil)
    assertTrue(txtPage:find("[风剑]", 1, true) ~= nil)
    assertFalse(txtPage:find("|Hitem:", 1, true) ~= nil, "WoW escape codes should be stripped")
    assertEq(ns.Storage.db.exportedFilename, "note.txt")
    assertEq(ns.Storage.db.exportedTxt, txtPage)

    local txtAll = ns.Codec.ExportTxt("all", "note.txt")
    assertTrue(txtAll:find("# 第一页", 1, true) ~= nil)
    assertTrue(txtAll:find("# 第二页", 1, true) ~= nil)
    assertTrue(txtAll:find("[x] 打完MC", 1, true) ~= nil)
    _G.io = origIO

    -- Slash commands smoke test
    ns:HandleSlashCommand("export page")
    ns:HandleSlashCommand("export all")
    ns:HandleSlashCommand("share")
    ns:HandleSlashCommand("import")
end)

--------------------------------------------------------------------------------
-- 11. Zero-Copy In-Game Sharing (ShareTransport: Chunked Addon + Chat Filter)
--------------------------------------------------------------------------------
test("ShareTransport chunked addon transfer, chat filter linkify, and SetItemRef import", function()
    ns.ShareTransport._initialized = false
    ns.ShareTransport:Init()

    -- 1. Send a long checklist note (> 400 bytes -> multiple chunks) via WHISPER
    local longChecklist = "[x] 阶段一：准备火抗药水 x10\n[ ] 阶段二：集合黑石山 (42.1, 61.5)\n"
        .. string.rep("[ ] 备战物资清单条目测试内容\n", 12)
    local okSend, chunks = ns.ShareTransport:SendToPlayerOrChannel("WHISPER", "吉安娜", "MC团本备战", longChecklist)
    assertTrue(okSend)
    assertTrue(chunks >= 2, "long note should split into multiple chunks")
    assertEq(#MockWoW._sentAddonMsgs, chunks + 1, "should send 1 header + N data packets")

    -- Simulate receiver getting all packets via OnAddonMessage
    local receivedEntry = nil
    local onRecv = function(entry) receivedEntry = entry end
    ns.EventBus:Register("SHARE_RECEIVED", onRecv)
    for i = 1, #MockWoW._sentAddonMsgs do
        local pkt = MockWoW._sentAddonMsgs[i]
        ns.ShareTransport:OnAddonMessage(pkt.prefix, pkt.msg, pkt.channel, "萨尔")
    end
    ns.EventBus:Unregister("SHARE_RECEIVED", onRecv)

    assertTrue(receivedEntry ~= nil, "receiver should assemble and decrypt note")
    assertEq(receivedEntry.sender, "萨尔")
    assertEq(receivedEntry.title, "MC团本备战")
    assertEq(receivedEntry.content, longChecklist)

    -- 2. Simulate clicking |Haddon:wownote:<id>|h via SetItemRef
    local link = "addon:wownote:" .. tostring(receivedEntry.id)
    _G.SetItemRef(link)
    assertTrue(ns.Dialogs._receiveShareFrame ~= nil and ns.Dialogs._receiveShareFrame:IsShown())

    -- Click "Save as New Page" -> auto-converts to checklist!
    local beforeCount = ns.NoteManager:GetPageCount()
    ns.Dialogs._receiveShareFrame.btnNewPage._scripts["OnClick"]()
    assertEq(ns.NoteManager:GetPageCount(), beforeCount + 1)
    local active = ns.NoteManager:GetActivePage()
    assertEq(active.title, "MC团本备战")
    assertEq(active.mode, "checklist")
    assertTrue(#active.items >= 14)

    -- 3. Chat filter turns pasted !WN1!...! in normal chat into clickable |Haddon:wownote:...|h link
    local shortEnc = ns.Codec.Encrypt("黑龙门任务坐标 55.2, 63.4")
    local block, filteredMsg = ns.ShareTransport:FilterChatMessage("给你发个攻略 " .. shortEnc, "安度因")
    assertFalse(block)
    assertTrue(filteredMsg ~= nil)
    assertTrue(filteredMsg:find("|Haddon:wownote:", 1, true) ~= nil)
    assertFalse(filteredMsg:find("!WN1!", 1, true) ~= nil)
end)

--------------------------------------------------------------------------------
-- Summary
--------------------------------------------------------------------------------
print(string.format("\n=== Test Summary: %d passed, %d failed ===", passed, failed))
if failed > 0 then
    for i = 1, #failures do
        print(string.format("  FAILED: %s -> %s", failures[i].name, failures[i].err))
    end
    os.exit(1)
end
