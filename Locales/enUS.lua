local _, ns = ...
if type(ns) ~= "table" then
    ns = _G and _G.WowNote or {}
end

local L = {
    -- General
    ADDON_TITLE = "wownote",
    DEFAULT_PAGE_TITLE = "Untitled Note",
    NEW_PAGE = "+ New Page",
    SEARCH_PLACEHOLDER = "Search title, content, items...",
    UNTITLED = "Untitled",

    -- Modes & Toolbar
    MODE_TEXT = "Text",
    MODE_CHECKLIST = "Checklist",
    FORMAT_PLAIN = "Plain Name",
    FORMAT_LINK = "Game Link",
    LOCKED = "Locked",
    UNLOCKED = "Editable",
    QUICK_BAR_SHOW = "Quick Insert",
    QUICK_BAR_HIDE = "Hide Bar",
    UNDO = "Undo",
    DEBUG_BTN = "Debug",
    SETTINGS_BTN = "Settings",
    EXPORT_TXT_BTN = "TXT",
    SHARE_BTN = "Share",
    IMPORT_BTN = "Import",

    -- Export TXT Dialog
    EXPORT_TXT_TITLE = "Export Note to TXT",
    EXPORT_SCOPE_PAGE = "Current Page",
    EXPORT_SCOPE_ALL = "All Pages",
    EXPORT_FILENAME = "File:",
    EXPORT_SAVE_CACHE = "Save to note.txt Cache",
    EXPORT_TXT_HINT = "WoW restricts direct file writes: press Ctrl+C to copy, or click Save Cache -> /reload -> double-click export_note.bat in addon folder to generate note.txt.",
    EXPORT_SAVED_OK = "Saved to export cache (%s). After /reload, run export_note.bat to write %s.",

    -- Encrypted Share / Import Dialog
    SHARE_TITLE = "Encrypted Share Export / Import",
    SHARE_TAB_EXPORT = "Encrypt & Copy",
    SHARE_TAB_IMPORT = "Decrypt & Insert",
    SHARE_EXPORT_HINT = "Encrypted string is safe for WoW chat & clipboard. Press Ctrl+C to send to other players.",
    SHARE_IMPORT_HINT = "Press Ctrl+V to paste a !WN1!...! share string, then click Decrypt & Insert at Cursor.",
    SHARE_IMPORT_BTN = "Decrypt & Insert at Cursor",
    SHARE_IMPORT_OK = "Decrypted and inserted %d chars at cursor",
    SHARE_ERR_EMPTY = "Please paste an encrypted string first.",
    SHARE_ERR_FORMAT = "Invalid format: string must start with !WN1! and end with !",
    SHARE_ERR_CHECKSUM = "Decryption failed: string is corrupted or incomplete.",
    SHARE_LINK_PREFIX = "wownote Share",
    SHARE_RECEIVED_CHAT = "Received note from %s: %s (click to import)",
    SHARE_LINK_EXPIRED = "This shared note link has expired.",
    SHARE_SEND_LABEL = "In-Game Send (Zero-Copy):",
    SHARE_SEND_TARGET_PH = "Player name (blank=target)",
    SHARE_SEND_WHISPER = "Whisper",
    SHARE_SEND_PARTY = "Party",
    SHARE_SEND_RAID = "Raid",
    SHARE_SEND_GUILD = "Guild",
    SHARE_SENT_OK = "Sent to %s (%d chunk(s)). Receiver can click the chat link to import!",
    SHARE_SEND_NO_TARGET = "Enter a player name or target a player first.",
    SHARE_RECV_TITLE = "Received Shared Note",
    SHARE_RECV_FROM = "From: %s",
    SHARE_RECV_INSERT = "Insert at Cursor",
    SHARE_RECV_NEWPAGE = "Save as New Page",
    SHARE_RECV_SAVED_PAGE = "Saved shared note as new page: %s",

    -- Checklist Controls
    ADD_ITEM_PLACEHOLDER = "Add new item (Press Enter)...",
    UNCHECK_ALL = "Uncheck All",
    HIDE_COMPLETED = "Hide Done",
    COMPLETED_BOTTOM = "Done to Bottom",
    CLEAR_COMPLETED = "Clear Done",
    ITEM_UP = "Up",
    ITEM_DOWN = "Down",
    ITEM_DELETE = "Del",

    -- Context Menu
    MENU_RENAME = "Rename",
    MENU_PIN = "Pin to Top",
    MENU_UNPIN = "Unpin",
    MENU_DUPLICATE = "Duplicate",
    MENU_MOVE_UP = "Move Up",
    MENU_MOVE_DOWN = "Move Down",
    MENU_SCOPE_CHAR = "Character Only",
    MENU_SCOPE_ACCOUNT = "Account Shared",
    MENU_DELETE = "Delete Page",

    -- Dialogs
    CONFIRM_DELETE_TITLE = "Delete Page",
    CONFIRM_DELETE_MSG = "Are you sure you want to delete \"%s\"? This cannot be undone.",
    RENAME_TITLE = "Rename Page",
    BTN_CONFIRM = "Confirm",
    BTN_CANCEL = "Cancel",
    BTN_CLOSE = "Close",
    BTN_COPY_ALL = "Select All (Ctrl+C)",
    BTN_CLEAR = "Clear",
    BTN_RUN_TEST = "Run Self-Test",
    BTN_TOGGLE_DEBUG = "Debug Mode",

    -- Quick Insert Bar
    QI_TARGET = "Target",
    QI_MOUSEOVER = "Mouseover",
    QI_AURAS = "Auras",
    QI_QUESTS = "Quests",
    QI_PARTY = "Party/Raid",
    QI_LOCATION = "Location",
    QI_WAYPOINT = "Waypoint",
    QI_RECENT = "Recent",
    QI_INSERT_ALL_PARTY = "Insert Whole Group",

    -- Status & Notices
    STATUS_CHARS = "%d / %d chars",
    STATUS_ITEMS = "%d / %d done",
    STATUS_SAVED = "Saved %s",
    STATUS_FORMAT = "Format: %s",
    STATUS_DEBUG_ON = "[DEBUG]",
    STATUS_READONLY = "Page is locked (read-only)",
    STATUS_COMBAT_SECRET = "Restricted in combat (Secret Value); try after combat",
    STATUS_NO_TARGET = "No target selected",
    STATUS_NO_MOUSEOVER = "No mouseover unit",
    STATUS_NO_LOCATION = "Unable to read current map/location",
    STATUS_NO_WAYPOINT = "No map waypoint set",
    STATUS_NO_HOVER = "No hovered tooltip entity cached",
    STATUS_NO_AURAS = "No readable auras found",
    STATUS_NO_QUESTS = "No active quests found",
    STATUS_NO_PARTY = "Not in a party or raid",
    STATUS_NO_RECENT = "No recent entities cached",
    STATUS_TEXT_LIMIT = "Text soft limit (%d chars) reached; consider creating a new page",
    STATUS_ITEM_LIMIT = "Checklist limit (%d items) reached; consider creating a new page",
    STATUS_CAPTURED = "Inserted: %s",
    STATUS_MAP_CAPTURED = "Map coords inserted: %s",
    STATUS_ERROR_NOTICE = "Error captured (%d) - click Debug or run /wn dump",

    -- Slash Commands & Help
    HELP_HEADER = "wownote commands:",
    HELP_TOGGLE = "/wn - Toggle main window",
    HELP_NEW = "/wn new [title] - Create a new page",
    HELP_DIAG = "/wn diag - Open diagnostic & debug log viewer",
    HELP_DUMP = "/wn dump - Open copyable bug report & diagnostic dump",
    HELP_DEBUG = "/wn debug [on|off] - Toggle verbose debug mode",
    HELP_TEST = "/wn test - Run in-game API & module self-test",
    HELP_RESETPOS = "/wn resetpos - Reset window position and size",
    DEBUG_ENABLED = "Debug mode ENABLED (log level = DEBUG). Use /wn dump to copy report.",
    DEBUG_DISABLED = "Debug mode DISABLED (log level = INFO).",
    POS_RESET = "Window position and size reset to defaults.",

    -- Minimap Tooltip
    MINIMAP_TITLE = "wownote",
    MINIMAP_LEFT = "Left-Click: Toggle wownote",
    MINIMAP_RIGHT = "Right-Click: Open Debug / Diagnostics",
    MINIMAP_DRAG = "Drag: Move button",

    -- Diagnostics Window
    DIAG_TITLE = "wownote Diagnostics & Bug Report",
    DIAG_HINT = "Click 'Select All' then press Ctrl+C to copy and send to the developer for debugging.",
    DIAG_TAB_DUMP = "Bug Report (Copyable)",
    DIAG_TAB_LOGS = "Live Logs",
    DIAG_TAB_ERRORS = "Errors Only",

    -- Settings
    SETTINGS_TITLE = "wownote Settings",
    SET_OPEN_MODE = "Default Open Page:",
    SET_OPEN_CREATED = "Newest Created",
    SET_OPEN_UPDATED = "Recently Edited",
    SET_OPEN_VIEWED = "Last Viewed",
    SET_REALM_NAME = "Include realm name for players",
    SET_NPC_COORDS = "Include map & coords for NPCs",
    SET_DEBUG_MODE = "Enable Debug Mode (verbose logging)",

    -- Keybindings
    BINDING_HEADER_WOWNOTE = "wownote",
    BINDING_NAME_WOWNOTE_TOGGLE = "Toggle wownote Window",
    BINDING_NAME_WOWNOTE_CAPTURE_HOVER = "Capture Hovered Tooltip Entity",
    BINDING_NAME_WOWNOTE_NEW_PAGE = "Create New Note Page",
    BINDING_NAME_WOWNOTE_DIAG = "Open wownote Diagnostics",
}

ns.L = L

-- Register global binding strings for WoW Keybindings UI
if _G then
    _G.BINDING_HEADER_WOWNOTE = L.BINDING_HEADER_WOWNOTE
    _G.BINDING_NAME_WOWNOTE_TOGGLE = L.BINDING_NAME_WOWNOTE_TOGGLE
    _G.BINDING_NAME_WOWNOTE_CAPTURE_HOVER = L.BINDING_NAME_WOWNOTE_CAPTURE_HOVER
    _G.BINDING_NAME_WOWNOTE_NEW_PAGE = L.BINDING_NAME_WOWNOTE_NEW_PAGE
    _G.BINDING_NAME_WOWNOTE_DIAG = L.BINDING_NAME_WOWNOTE_DIAG
end

return L
