local _, ns = ...
if type(ns) ~= "table" then
    ns = _G and _G.WowNote or {}
end

local NoteManager = {
    _storage = nil,
    _idSeq = 0,
    _undoStacks = {},
    _activePageId = nil,
}

-- Generate a unique ID combining prefix, current timestamp, and sequence number.
local function generateId(prefix)
    NoteManager._idSeq = NoteManager._idSeq + 1
    local ts = ns.GetTimestamp and ns.GetTimestamp() or os.time()
    return string.format("%s_%d_%d", prefix, ts, NoteManager._idSeq)
end

-- Initialize NoteManager with storage, repair page ordering, and ensure an active page exists.
function NoteManager:Init(storage)
    self._storage = storage or ns.Storage
    self._undoStacks = {}
    self._activePageId = nil
    self:RepairPageOrders()
    if self:GetPageCount() == 0 then
        local L = ns.L or {}
        local page = self:CreatePage({
            title = (L.DEFAULT_PAGE_TITLE or "Untitled Note") .. " 1",
            mode = "text",
            scope = "account",
        })
        self._activePageId = page.id
    else
        self._activePageId = self:ResolveDefaultOpenPageId()
    end
    if ns.Logger then
        ns.Logger:Info("NoteManager", string.format("Ready with %d page(s), active=%s",
            self:GetPageCount(), tostring(self._activePageId)))
    end
end

-- Create an isolated NoteManager instance backed by a custom storage table (used in tests).
function NoteManager:CreateInstance(storage)
    local inst = setmetatable({
        _storage = storage,
        _idSeq = 0,
        _undoStacks = {},
        _activePageId = nil,
    }, { __index = NoteManager })
    inst:Init(storage)
    return inst
end

-- Return the underlying account or character storage table for a given scope.
function NoteManager:_GetStore(scope)
    return self._storage:GetScopeStore(scope)
end

-- Deduplicate and synchronize pageOrder arrays with stored page maps across all scopes.
function NoteManager:RepairPageOrders()
    local scopes = { "account", "char" }
    for s = 1, #scopes do
        local store = self:_GetStore(scopes[s])
        if store then
            store.pages = store.pages or {}
            store.pageOrder = store.pageOrder or {}
            local seen = {}
            local cleanOrder = {}
            for i = 1, #store.pageOrder do
                local id = store.pageOrder[i]
                if store.pages[id] and not seen[id] then
                    seen[id] = true
                    cleanOrder[#cleanOrder + 1] = id
                    store.pages[id].scope = scopes[s]
                end
            end
            for id, page in pairs(store.pages) do
                if not seen[id] then
                    seen[id] = true
                    cleanOrder[#cleanOrder + 1] = id
                    page.scope = scopes[s]
                end
            end
            store.pageOrder = cleanOrder
        end
    end
end

-- Look up a page by ID across account and character stores, returning the page and its scope.
function NoteManager:GetPage(pageId)
    if not pageId or not self._storage then
        return nil
    end
    local acc = self._storage.db and self._storage.db.pages and self._storage.db.pages[pageId]
    if acc then
        acc.scope = "account"
        return acc, "account"
    end
    local ch = self._storage.charDB and self._storage.charDB.pages and self._storage.charDB.pages[pageId]
    if ch then
        ch.scope = "char"
        return ch, "char"
    end
    return nil, nil
end

-- Return the currently active page ID, resolving a default if unset or deleted.
function NoteManager:GetActivePageId()
    if self._activePageId and self:GetPage(self._activePageId) then
        return self._activePageId
    end
    self._activePageId = self:ResolveDefaultOpenPageId()
    return self._activePageId
end

-- Return the currently active page object.
function NoteManager:GetActivePage()
    local id = self:GetActivePageId()
    if not id then
        return nil
    end
    return self:GetPage(id)
end

-- Switch the active page, trim inactive undo stacks, persist last viewed ID, and emit event.
function NoteManager:SetActivePage(pageId)
    local page = self:GetPage(pageId)
    if not page then
        return nil
    end
    self._activePageId = pageId
    self:TrimUndoStacks(pageId, 5)
    if self._storage and self._storage.SetLastViewedPageId then
        self._storage:SetLastViewedPageId(pageId)
    end
    if ns.EventBus then
        ns.EventBus:Emit("ACTIVE_PAGE_CHANGED", page)
    end
    return page
end

-- Return all pages across scopes ordered with pinned pages first.
function NoteManager:GetAllPagesOrdered()
    local pinned = {}
    local normal = {}
    local scopes = { "account", "char" }

    for s = 1, #scopes do
        local store = self:_GetStore(scopes[s])
        if store and store.pageOrder and store.pages then
            for i = 1, #store.pageOrder do
                local id = store.pageOrder[i]
                local page = store.pages[id]
                if page then
                    page.scope = scopes[s]
                    if page.pinned then
                        pinned[#pinned + 1] = page
                    else
                        normal[#normal + 1] = page
                    end
                end
            end
        end
    end

    local result = {}
    for i = 1, #pinned do
        result[#result + 1] = pinned[i]
    end
    for i = 1, #normal do
        result[#result + 1] = normal[i]
    end
    return result
end

-- Return the total number of pages stored across account and character scopes.
function NoteManager:GetPageCount()
    local count = 0
    if self._storage and self._storage.db and self._storage.db.pages then
        for _ in pairs(self._storage.db.pages) do
            count = count + 1
        end
    end
    if self._storage and self._storage.charDB and self._storage.charDB.pages then
        for _ in pairs(self._storage.charDB.pages) do
            count = count + 1
        end
    end
    return count
end

-- Determine which page ID to open by default based on the user's defaultOpenMode setting.
function NoteManager:ResolveDefaultOpenPageId()
    local mode = self._storage and self._storage:GetSetting("defaultOpenMode") or "latest_created"
    if mode == "last_viewed" then
        local lastId = self._storage:GetLastViewedPageId()
        if lastId and self:GetPage(lastId) then
            return lastId
        end
    end

    local pages = self:GetAllPagesOrdered()
    if #pages == 0 then
        return nil
    end

    local best = pages[1]
    for i = 2, #pages do
        local p = pages[i]
        if mode == "latest_updated" then
            if (p.updatedAt or 0) > (best.updatedAt or 0) then
                best = p
            end
        else
            -- default: latest_created
            if (p.createdAt or 0) > (best.createdAt or 0) then
                best = p
            end
        end
    end
    return best.id
end

--------------------------------------------------------------------------------
-- Undo Stack (up to 20 snapshots for active page, trimmed to 5 for inactive)
--------------------------------------------------------------------------------
-- Shallow-clone checklist item entries for lightweight undo snapshots.
local function cloneChecklistItems(items)
    if not items or #items == 0 then
        return {}
    end
    local copy = {}
    for i = 1, #items do
        local it = items[i]
        copy[i] = {
            id = it.id,
            text = it.text,
            checked = it.checked,
            updatedAt = it.updatedAt,
        }
    end
    return copy
end

-- Save a snapshot of the page's current mode content onto its undo stack.
function NoteManager:PushUndo(pageId)
    local page = self:GetPage(pageId)
    if not page then
        return
    end
    local stack = self._undoStacks[pageId]
    if not stack then
        stack = {}
        self._undoStacks[pageId] = stack
    end

    local isChecklist = (page.mode == "checklist")
    local top = stack[#stack]

    if isChecklist then
        local items = page.items or {}
        if top and top.mode == "checklist" and top.items and #top.items == #items then
            local same = true
            for i = 1, #items do
                if top.items[i].text ~= items[i].text or top.items[i].checked ~= items[i].checked then
                    same = false
                    break
                end
            end
            if same then
                return
            end
        end
        stack[#stack + 1] = {
            mode = "checklist",
            items = cloneChecklistItems(items),
        }
    else
        local txt = page.text or ""
        if top and top.mode == "text" and top.text == txt then
            return
        end
        stack[#stack + 1] = {
            mode = "text",
            text = txt,
        }
    end

    local maxUndo = ns.MAX_UNDO_HISTORY or 20
    while #stack > maxUndo do
        table.remove(stack, 1)
    end
end

-- Trim undo stacks of inactive pages to a smaller cap to reduce memory retention.
function NoteManager:TrimUndoStacks(keepPageId, maxInactive)
    local cap = maxInactive or 5
    for pid, stack in pairs(self._undoStacks) do
        if pid ~= keepPageId then
            while #stack > cap do
                table.remove(stack, 1)
            end
            if #stack == 0 then
                self._undoStacks[pid] = nil
            end
        end
    end
end

-- Return whether the specified page has at least one undo snapshot available.
function NoteManager:CanUndo(pageId)
    local stack = self._undoStacks[pageId]
    return stack ~= nil and #stack > 0
end

-- Restore the most recent undo snapshot for the specified page.
function NoteManager:Undo(pageId)
    local page = self:GetPage(pageId)
    local stack = self._undoStacks[pageId]
    if not page or not stack or #stack == 0 then
        return false
    end
    if page.locked then
        return false, "locked"
    end
    local snap = table.remove(stack)
    page.mode = snap.mode
    if snap.mode == "checklist" then
        page.items = snap.items or {}
        page.text = ""
    else
        page.text = snap.text or ""
        page.items = {}
    end
    page.updatedAt = ns.GetTimestamp()
    if ns.EventBus then
        ns.EventBus:Emit("PAGE_UPDATED", page, "undo")
    end
    return true
end

--------------------------------------------------------------------------------
-- Page CRUD
--------------------------------------------------------------------------------
-- Create a new note page with the provided options and insert it at the top of its scope order.
function NoteManager:CreatePage(opts)
    opts = opts or {}
    local scope = (opts.scope == "char") and "char" or "account"
    local store = self:_GetStore(scope)
    local ts = ns.GetTimestamp()
    local L = ns.L or {}

    local id = generateId("p")
    local title = ns.Trim(opts.title or "")
    if title == "" then
        title = string.format("%s %d", L.DEFAULT_PAGE_TITLE or "Untitled Note", self:GetPageCount() + 1)
    end

    local page = {
        id = id,
        title = title,
        mode = (opts.mode == "checklist") and "checklist" or "text",
        scope = scope,
        pinned = not not opts.pinned,
        locked = not not opts.locked,
        createdAt = opts.createdAt or ts,
        updatedAt = opts.updatedAt or ts,
        text = opts.text or "",
        items = opts.items and ns.DeepCopy(opts.items) or {},
    }

    store.pages[id] = page
    table.insert(store.pageOrder, 1, id)

    if ns.Logger then
        ns.Logger:Debug("NoteManager", "Created page " .. id .. " (" .. title .. ")")
    end
    if ns.EventBus then
        ns.EventBus:Emit("PAGES_CHANGED", "create", page)
    end
    return page
end

-- Update a page's title and emit page update notifications.
function NoteManager:RenamePage(pageId, newTitle)
    local page = self:GetPage(pageId)
    if not page then
        return false
    end
    local trimmed = ns.Trim(newTitle or "")
    if trimmed == "" then
        trimmed = (ns.L and ns.L.UNTITLED) or "Untitled"
    end
    page.title = trimmed
    page.updatedAt = ns.GetTimestamp()
    if ns.EventBus then
        ns.EventBus:Emit("PAGE_UPDATED", page, "rename")
        ns.EventBus:Emit("PAGES_CHANGED", "rename", page)
    end
    return true
end

-- Toggle a page's pinned state so it stays at the top of the sidebar list.
function NoteManager:TogglePin(pageId)
    local page = self:GetPage(pageId)
    if not page then
        return false
    end
    page.pinned = not page.pinned
    page.updatedAt = ns.GetTimestamp()
    if ns.EventBus then
        ns.EventBus:Emit("PAGES_CHANGED", "pin", page)
    end
    return page.pinned
end

-- Toggle a page's read-only lock state to prevent accidental edits.
function NoteManager:ToggleLock(pageId)
    local page = self:GetPage(pageId)
    if not page then
        return false
    end
    page.locked = not page.locked
    if ns.EventBus then
        ns.EventBus:Emit("PAGE_UPDATED", page, "lock")
    end
    return page.locked
end

-- Move a page between account-wide and character-only storage scopes.
function NoteManager:SetPageScope(pageId, newScope)
    local targetScope = (newScope == "char") and "char" or "account"
    local page, currentScope = self:GetPage(pageId)
    if not page or currentScope == targetScope then
        return false
    end
    local oldStore = self:_GetStore(currentScope)
    local newStore = self:_GetStore(targetScope)

    oldStore.pages[pageId] = nil
    for i = #oldStore.pageOrder, 1, -1 do
        if oldStore.pageOrder[i] == pageId then
            table.remove(oldStore.pageOrder, i)
        end
    end

    page.scope = targetScope
    page.updatedAt = ns.GetTimestamp()
    newStore.pages[pageId] = page
    table.insert(newStore.pageOrder, 1, pageId)

    if ns.EventBus then
        ns.EventBus:Emit("PAGES_CHANGED", "scope", page)
    end
    return true
end

-- Clone an existing page (including its checklist items) into a new unpinned page.
function NoteManager:DuplicatePage(pageId)
    local page, scope = self:GetPage(pageId)
    if not page then
        return nil
    end
    local copyItems = {}
    for i = 1, #(page.items or {}) do
        local it = page.items[i]
        copyItems[i] = {
            id = generateId("i"),
            text = it.text,
            checked = it.checked,
            updatedAt = ns.GetTimestamp(),
        }
    end
    return self:CreatePage({
        title = page.title .. " (Copy)",
        mode = page.mode,
        scope = scope,
        pinned = false,
        locked = false,
        text = page.text,
        items = copyItems,
    })
end

-- Reorder a page up or down within its pinned/unpinned group in the same scope.
function NoteManager:MovePage(pageId, direction)
    local page, scope = self:GetPage(pageId)
    if not page then
        return false
    end
    local store = self:_GetStore(scope)
    local order = store.pageOrder
    local idx = nil
    for i = 1, #order do
        if order[i] == pageId then
            idx = i
            break
        end
    end
    if not idx then
        return false
    end

    local step = (direction == "up") and -1 or 1
    local swapIdx = idx + step
    while swapIdx >= 1 and swapIdx <= #order do
        local other = store.pages[order[swapIdx]]
        if other and (not not other.pinned) == (not not page.pinned) then
            order[idx], order[swapIdx] = order[swapIdx], order[idx]
            if ns.EventBus then
                ns.EventBus:Emit("PAGES_CHANGED", "reorder", page)
            end
            return true
        end
        swapIdx = swapIdx + step
    end
    return false
end

-- Delete a page by ID, clearing its undo stack and auto-creating a fallback page if none remain.
function NoteManager:DeletePage(pageId)
    local page, scope = self:GetPage(pageId)
    if not page then
        return false
    end
    local store = self:_GetStore(scope)
    store.pages[pageId] = nil
    for i = #store.pageOrder, 1, -1 do
        if store.pageOrder[i] == pageId then
            table.remove(store.pageOrder, i)
        end
    end
    self._undoStacks[pageId] = nil

    if self:GetPageCount() == 0 then
        local created = self:CreatePage({})
        self._activePageId = created.id
    elseif self._activePageId == pageId then
        self._activePageId = self:ResolveDefaultOpenPageId()
    end

    if ns.EventBus then
        ns.EventBus:Emit("PAGES_CHANGED", "delete", pageId)
        ns.EventBus:Emit("ACTIVE_PAGE_CHANGED", self:GetActivePage())
    end
    return true
end

--------------------------------------------------------------------------------
-- Text Operations
--------------------------------------------------------------------------------
-- Update a text-mode page's body content, enforcing the soft character limit and optional undo capture.
function NoteManager:UpdateText(pageId, newText, recordUndo)
    local page = self:GetPage(pageId)
    if not page then
        return false, "not_found"
    end
    if page.locked then
        return false, "locked"
    end
    newText = tostring(newText or "")
    local limit = ns.MAX_TEXT_LENGTH or 16000
    local truncated = false
    if #newText > limit then
        newText = newText:sub(1, limit)
        truncated = true
    end
    if recordUndo then
        self:PushUndo(pageId)
    end
    page.text = newText
    page.updatedAt = ns.GetTimestamp()
    if ns.EventBus then
        ns.EventBus:Emit("PAGE_UPDATED", page, "text")
    end
    return true, truncated and "limit_reached" or nil
end

--------------------------------------------------------------------------------
-- Dual-Mode Lossless Conversion (Text <-> Checklist)
--------------------------------------------------------------------------------
-- Losslessly convert a page between "text" and "checklist" modes while freeing the inactive buffer.
function NoteManager:ConvertMode(pageId, targetMode)
    local page = self:GetPage(pageId)
    if not page then
        return false, "not_found"
    end
    if page.locked then
        return false, "locked"
    end
    if page.mode == targetMode then
        return true
    end

    self:PushUndo(pageId)
    local ts = ns.GetTimestamp()

    if targetMode == "checklist" then
        local items = {}
        local limit = ns.MAX_CHECKLIST_ITEMS or 200
        local text = page.text or ""
        for line in (text .. "\n"):gmatch("([^\r\n]*)\r?\n") do
            local trimmed = ns.Trim(line)
            if trimmed ~= "" then
                if #items >= limit then
                    break
                end
                local checked = false
                local content = trimmed
                local mark, rest = trimmed:match("^%[([xX ])%]%s*(.*)$")
                if mark then
                    checked = (mark == "x" or mark == "X")
                    content = rest
                end
                items[#items + 1] = {
                    id = generateId("i"),
                    text = content,
                    checked = checked,
                    updatedAt = ts,
                }
            end
        end
        page.items = items
        page.text = ""
        page.mode = "checklist"
    else
        local lines = {}
        for i = 1, #(page.items or {}) do
            local it = page.items[i]
            local prefix = it.checked and "[x] " or "[ ] "
            lines[#lines + 1] = prefix .. tostring(it.text or "")
        end
        page.text = table.concat(lines, "\n")
        page.items = {}
        page.mode = "text"
    end

    page.updatedAt = ts
    if ns.EventBus then
        ns.EventBus:Emit("PAGE_UPDATED", page, "mode")
        ns.EventBus:Emit("PAGES_CHANGED", "mode", page)
    end
    return true
end

--------------------------------------------------------------------------------
-- Checklist Item Operations
--------------------------------------------------------------------------------
-- Return the number of completed items and total items for a checklist page.
function NoteManager:GetChecklistProgress(page)
    if not page or not page.items then
        return 0, 0
    end
    local done, total = 0, #page.items
    for i = 1, total do
        if page.items[i].checked then
            done = done + 1
        end
    end
    return done, total
end

-- Append a new item to a checklist page, enforcing the per-page item limit.
function NoteManager:AddChecklistItem(pageId, text, checked)
    local page = self:GetPage(pageId)
    if not page then
        return nil, "not_found"
    end
    if page.locked then
        return nil, "locked"
    end
    page.items = page.items or {}
    local limit = ns.MAX_CHECKLIST_ITEMS or 200
    if #page.items >= limit then
        return nil, "limit_reached"
    end
    self:PushUndo(pageId)
    local ts = ns.GetTimestamp()
    local item = {
        id = generateId("i"),
        text = tostring(text or ""),
        checked = not not checked,
        updatedAt = ts,
    }
    page.items[#page.items + 1] = item
    page.updatedAt = ts
    if ns.EventBus then
        ns.EventBus:Emit("PAGE_UPDATED", page, "item_add")
        ns.EventBus:Emit("PAGES_CHANGED", "progress", page)
    end
    return item
end

-- Update the text and/or checked state of a specific checklist item.
function NoteManager:UpdateChecklistItem(pageId, itemId, newText, newChecked)
    local page = self:GetPage(pageId)
    if not page or not page.items then
        return false, "not_found"
    end
    if page.locked then
        return false, "locked"
    end
    for i = 1, #page.items do
        local it = page.items[i]
        if it.id == itemId then
            self:PushUndo(pageId)
            if newText ~= nil then
                it.text = tostring(newText)
            end
            if newChecked ~= nil then
                it.checked = not not newChecked
            end
            it.updatedAt = ns.GetTimestamp()
            page.updatedAt = it.updatedAt
            if ns.EventBus then
                ns.EventBus:Emit("PAGE_UPDATED", page, "item_update")
                ns.EventBus:Emit("PAGES_CHANGED", "progress", page)
            end
            return true
        end
    end
    return false, "item_not_found"
end

-- Remove a specific item from a checklist page.
function NoteManager:DeleteChecklistItem(pageId, itemId)
    local page = self:GetPage(pageId)
    if not page or not page.items then
        return false, "not_found"
    end
    if page.locked then
        return false, "locked"
    end
    for i = 1, #page.items do
        if page.items[i].id == itemId then
            self:PushUndo(pageId)
            table.remove(page.items, i)
            page.updatedAt = ns.GetTimestamp()
            if ns.EventBus then
                ns.EventBus:Emit("PAGE_UPDATED", page, "item_delete")
                ns.EventBus:Emit("PAGES_CHANGED", "progress", page)
            end
            return true
        end
    end
    return false, "item_not_found"
end

-- Move a checklist item one position up or down in the list.
function NoteManager:MoveChecklistItem(pageId, itemId, direction)
    local page = self:GetPage(pageId)
    if not page or not page.items then
        return false
    end
    if page.locked then
        return false, "locked"
    end
    local idx = nil
    for i = 1, #page.items do
        if page.items[i].id == itemId then
            idx = i
            break
        end
    end
    if not idx then
        return false
    end
    local targetIdx = (direction == "up") and (idx - 1) or (idx + 1)
    if targetIdx < 1 or targetIdx > #page.items then
        return false
    end
    self:PushUndo(pageId)
    page.items[idx], page.items[targetIdx] = page.items[targetIdx], page.items[idx]
    page.updatedAt = ns.GetTimestamp()
    if ns.EventBus then
        ns.EventBus:Emit("PAGE_UPDATED", page, "item_move")
    end
    return true
end

-- Reset all items on a checklist page to unchecked for recurring reuse.
function NoteManager:UncheckAllItems(pageId)
    local page = self:GetPage(pageId)
    if not page or not page.items then
        return false
    end
    if page.locked then
        return false, "locked"
    end
    self:PushUndo(pageId)
    local ts = ns.GetTimestamp()
    for i = 1, #page.items do
        page.items[i].checked = false
        page.items[i].updatedAt = ts
    end
    page.updatedAt = ts
    if ns.EventBus then
        ns.EventBus:Emit("PAGE_UPDATED", page, "uncheck_all")
        ns.EventBus:Emit("PAGES_CHANGED", "progress", page)
    end
    return true
end

-- Delete all checked items from a checklist page.
function NoteManager:ClearCompletedItems(pageId)
    local page = self:GetPage(pageId)
    if not page or not page.items then
        return false
    end
    if page.locked then
        return false, "locked"
    end
    self:PushUndo(pageId)
    local kept = {}
    for i = 1, #page.items do
        if not page.items[i].checked then
            kept[#kept + 1] = page.items[i]
        end
    end
    page.items = kept
    page.updatedAt = ns.GetTimestamp()
    if ns.EventBus then
        ns.EventBus:Emit("PAGE_UPDATED", page, "clear_completed")
        ns.EventBus:Emit("PAGES_CHANGED", "progress", page)
    end
    return true
end

-- Return checklist items filtered and sorted according to hideCompleted and completedAtBottom settings.
function NoteManager:GetVisibleChecklistItems(page)
    if not page or not page.items then
        return {}
    end
    local hideDone = self._storage and self._storage:GetSetting("hideCompleted") or false
    local doneBottom = self._storage and self._storage:GetSetting("completedAtBottom") or false

    local unchecked = {}
    local checked = {}
    local flat = {}

    for i = 1, #page.items do
        local it = page.items[i]
        if not (hideDone and it.checked) then
            if doneBottom then
                if it.checked then
                    checked[#checked + 1] = it
                else
                    unchecked[#unchecked + 1] = it
                end
            else
                flat[#flat + 1] = it
            end
        end
    end

    if doneBottom then
        for i = 1, #unchecked do
            flat[#flat + 1] = unchecked[i]
        end
        for i = 1, #checked do
            flat[#flat + 1] = checked[i]
        end
    end
    return flat
end

--------------------------------------------------------------------------------
-- Full-Text Search (title, body, checklist items)
--------------------------------------------------------------------------------
-- Perform case-insensitive full-text search across page titles, text bodies, and checklist items.
function NoteManager:SearchPages(query)
    local all = self:GetAllPagesOrdered()
    local q = ns.Trim(query or ""):lower()
    if q == "" then
        return all
    end
    local results = {}
    for i = 1, #all do
        local p = all[i]
        local matched = false
        if (p.title or ""):lower():find(q, 1, true) then
            matched = true
        elseif (p.text or ""):lower():find(q, 1, true) then
            matched = true
        elseif p.items then
            for j = 1, #p.items do
                if (p.items[j].text or ""):lower():find(q, 1, true) then
                    matched = true
                    break
                end
            end
        end
        if matched then
            results[#results + 1] = p
        end
    end
    return results
end

ns.NoteManager = NoteManager
return NoteManager
