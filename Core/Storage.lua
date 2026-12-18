local _, ns = ...
if type(ns) ~= "table" then
    ns = _G and _G.WowNote or {}
end

local Storage = {
    db = nil,
    charDB = nil,
    _initialized = false,
}

local DEFAULT_SETTINGS = {
    defaultOpenMode = "latest_created", -- "latest_created" | "latest_updated" | "last_viewed"
    insertFormat = "plain",             -- "plain" | "link"
    includeRealmName = false,
    includeCoordsOnNpc = true,
    completedAtBottom = false,
    hideCompleted = false,
    logLevel = "INFO",
}

local DEFAULT_CHAR_DB = {
    schemaVersion = ns.SCHEMA_VERSION or 1,
    pages = {},
    pageOrder = {},
    lastViewedPageId = nil,
    quickBarVisible = true,
    window = {
        point = "CENTER",
        relPoint = "CENTER",
        x = 0,
        y = 0,
        width = 760,
        height = 500,
    },
    minimap = {
        angle = 225,
        hidden = false,
    },
}

local function applyDefaults(target, defaults)
    for k, v in pairs(defaults) do
        if target[k] == nil then
            if type(v) == "table" then
                target[k] = ns.DeepCopy(v)
            else
                target[k] = v
            end
        elseif type(v) == "table" and type(target[k]) == "table" then
            applyDefaults(target[k], v)
        end
    end
end

function Storage:MigrateAccountDB(db)
    local ver = tonumber(db.schemaVersion) or 0
    if ver < 1 then
        db.schemaVersion = 1
        db.settings = db.settings or {}
        db.pages = db.pages or {}
        db.pageOrder = db.pageOrder or {}
        db.lastDiagLogs = db.lastDiagLogs or {}
    end
    -- Future schema migrations go here
    db.schemaVersion = ns.SCHEMA_VERSION or 1
end

function Storage:MigrateCharDB(cdb)
    local ver = tonumber(cdb.schemaVersion) or 0
    if ver < 1 then
        cdb.schemaVersion = 1
        cdb.pages = cdb.pages or {}
        cdb.pageOrder = cdb.pageOrder or {}
    end
    cdb.schemaVersion = ns.SCHEMA_VERSION or 1
end

function Storage:Init(customDB, customCharDB)
    if customDB then
        self.db = customDB
    else
        _G.WowNoteDB = _G.WowNoteDB or {}
        self.db = _G.WowNoteDB
    end

    if customCharDB then
        self.charDB = customCharDB
    else
        _G.WowNoteCharDB = _G.WowNoteCharDB or {}
        self.charDB = _G.WowNoteCharDB
    end

    self:MigrateAccountDB(self.db)
    self:MigrateCharDB(self.charDB)

    self.db.settings = self.db.settings or {}
    applyDefaults(self.db.settings, DEFAULT_SETTINGS)
    self.db.pages = self.db.pages or {}
    self.db.pageOrder = self.db.pageOrder or {}
    self.db.lastDiagLogs = self.db.lastDiagLogs or {}

    applyDefaults(self.charDB, DEFAULT_CHAR_DB)

    -- Sync logger level from persisted settings
    if ns.Logger and self.db.settings.logLevel then
        ns.Logger:SetLevel(self.db.settings.logLevel)
    end

    self._initialized = true
    if ns.Logger then
        ns.Logger:Info("Storage", "Initialized (schema v" .. tostring(self.db.schemaVersion) .. ")")
    end
    return self.db, self.charDB
end

function Storage:GetSetting(key)
    if not self.db or not self.db.settings then
        return DEFAULT_SETTINGS[key]
    end
    if self.db.settings[key] == nil then
        return DEFAULT_SETTINGS[key]
    end
    return self.db.settings[key]
end

function Storage:SetSetting(key, value, silent)
    if not self.db then
        return
    end
    self.db.settings = self.db.settings or {}
    self.db.settings[key] = value
    if not silent and ns.EventBus then
        ns.EventBus:Emit("SETTING_CHANGED", key, value)
    end
end

function Storage:GetSettingsSummary()
    if not self.db or not self.db.settings then
        return "(uninitialized)"
    end
    local s = self.db.settings
    return string.format(
        "open=%s, fmt=%s, realm=%s, npcCoords=%s, doneBottom=%s, hideDone=%s, log=%s",
        tostring(s.defaultOpenMode),
        tostring(s.insertFormat),
        tostring(s.includeRealmName),
        tostring(s.includeCoordsOnNpc),
        tostring(s.completedAtBottom),
        tostring(s.hideCompleted),
        tostring(s.logLevel)
    )
end

function Storage:GetWindowState()
    if not self.charDB then
        return ns.DeepCopy(DEFAULT_CHAR_DB.window)
    end
    self.charDB.window = self.charDB.window or ns.DeepCopy(DEFAULT_CHAR_DB.window)
    return self.charDB.window
end

function Storage:SaveWindowState(point, relPoint, x, y, width, height)
    if not self.charDB then
        return
    end
    self.charDB.window = {
        point = point or "CENTER",
        relPoint = relPoint or "CENTER",
        x = math.floor((x or 0) + 0.5),
        y = math.floor((y or 0) + 0.5),
        width = math.floor((width or 760) + 0.5),
        height = math.floor((height or 500) + 0.5),
    }
end

function Storage:ResetWindowState()
    if not self.charDB then
        return
    end
    self.charDB.window = ns.DeepCopy(DEFAULT_CHAR_DB.window)
    if ns.EventBus then
        ns.EventBus:Emit("WINDOW_RESET")
    end
end

function Storage:GetMinimapState()
    if not self.charDB then
        return ns.DeepCopy(DEFAULT_CHAR_DB.minimap)
    end
    self.charDB.minimap = self.charDB.minimap or ns.DeepCopy(DEFAULT_CHAR_DB.minimap)
    return self.charDB.minimap
end

function Storage:SetLastViewedPageId(pageId)
    if self.charDB then
        self.charDB.lastViewedPageId = pageId
    end
end

function Storage:GetLastViewedPageId()
    return self.charDB and self.charDB.lastViewedPageId or nil
end

function Storage:GetQuickBarVisible()
    if not self.charDB then
        return true
    end
    if self.charDB.quickBarVisible == nil then
        return true
    end
    return self.charDB.quickBarVisible
end

function Storage:SetQuickBarVisible(visible)
    if self.charDB then
        self.charDB.quickBarVisible = not not visible
    end
end

function Storage:GetScopeStore(scope)
    if scope == "char" then
        return self.charDB
    end
    return self.db
end

ns.Storage = Storage
return Storage
