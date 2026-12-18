local _, ns = ...
if type(ns) ~= "table" then
    ns = _G and _G.WowNote or {}
end

local locale = GetLocale and GetLocale() or "zhCN"
if locale ~= "zhCN" and locale ~= "zhTW" then
    return ns.L
end

local L = ns.L or {}
local zhCN = {
    -- General
    ADDON_TITLE = "wownote 记事本",
    DEFAULT_PAGE_TITLE = "未命名笔记",
    NEW_PAGE = "+ 新建页面",
    SEARCH_PLACEHOLDER = "搜索标题、正文或清单条目...",
    UNTITLED = "未命名",

    -- Modes & Toolbar
    MODE_TEXT = "普通记录",
    MODE_CHECKLIST = "多选框",
    FORMAT_PLAIN = "纯名称",
    FORMAT_LINK = "游戏链接",
    LOCKED = "已锁定",
    UNLOCKED = "可编辑",
    QUICK_BAR_SHOW = "快插栏",
    QUICK_BAR_HIDE = "隐藏快插",
    UNDO = "撤销",
    DEBUG_BTN = "诊断",
    SETTINGS_BTN = "设置",
    EXPORT_TXT_BTN = "导出TXT",
    SHARE_BTN = "加密分享",
    IMPORT_BTN = "解密导入",

    -- Export TXT Dialog
    EXPORT_TXT_TITLE = "导出记事本为 TXT",
    EXPORT_SCOPE_PAGE = "仅导出本页",
    EXPORT_SCOPE_ALL = "导出全部页面",
    EXPORT_FILENAME = "文件名:",
    EXPORT_SAVE_CACHE = "写入 note.txt 导出缓存",
    EXPORT_TXT_HINT = "受魔兽沙盒限制无法直接写盘：可按 Ctrl+C 直接复制，或点击“写入导出缓存”后 /reload，再双击插件目录下的 export_note.bat 自动生成 note.txt。",
    EXPORT_SAVED_OK = "已写入导出缓存（%s）。执行 /reload 后双击插件目录内的 export_note.bat 即可生成 %s。",

    -- Encrypted Share / Import Dialog
    SHARE_TITLE = "记事本加密分享 / 解密导入",
    SHARE_TAB_EXPORT = "加密导出 (复制发送)",
    SHARE_TAB_IMPORT = "解密导入 (插入光标处)",
    SHARE_EXPORT_HINT = "已加密并编码为纯 ASCII 字符串（可直接发在游戏聊天/QQ/微信）。按 Ctrl+C 复制发送给其他玩家。",
    SHARE_IMPORT_HINT = "按 Ctrl+V 粘贴收到的 !WN1!...! 加密字符串，点击下方按钮即可解密并插入到当前光标处。",
    SHARE_IMPORT_BTN = "解密并插入光标处",
    SHARE_IMPORT_OK = "已解密并插入 %d 字符到光标处",
    SHARE_ERR_EMPTY = "请先粘贴加密字符串。",
    SHARE_ERR_FORMAT = "格式无效：加密串必须以 !WN1! 开头并以 ! 结尾。",
    SHARE_ERR_CHECKSUM = "解密校验失败：内容可能不完整或已被篡改。",
    SHARE_LINK_PREFIX = "wownote分享",
    SHARE_RECEIVED_CHAT = "收到来自 %s 的笔记分享：%s（点击直接导入）",
    SHARE_LINK_EXPIRED = "该分享链接已过期。",
    SHARE_SEND_LABEL = "游戏内直传（对方免复制）:",
    SHARE_SEND_TARGET_PH = "玩家名（留空取当前目标）",
    SHARE_SEND_WHISPER = "密语发送",
    SHARE_SEND_PARTY = "发小队",
    SHARE_SEND_RAID = "发团队",
    SHARE_SEND_GUILD = "发公会",
    SHARE_SENT_OK = "已通过插件频道发送给 %s（分 %d 片），对方点击聊天链接即可一键导入！",
    SHARE_SEND_NO_TARGET = "请先输入玩家名或选中一名玩家作为目标。",
    SHARE_RECV_TITLE = "收到笔记分享",
    SHARE_RECV_FROM = "发送者: %s",
    SHARE_RECV_INSERT = "插入到光标处",
    SHARE_RECV_NEWPAGE = "另存为新页面",
    SHARE_RECV_SAVED_PAGE = "已将分享内容另存为新页面：%s",

    -- Checklist Controls
    ADD_ITEM_PLACEHOLDER = "输入新条目，按 Enter 添加...",
    UNCHECK_ALL = "全部取消勾选",
    HIDE_COMPLETED = "隐藏已完成",
    COMPLETED_BOTTOM = "已完成沉底",
    CLEAR_COMPLETED = "清空已完成",
    ITEM_UP = "上",
    ITEM_DOWN = "下",
    ITEM_DELETE = "删",

    -- Context Menu
    MENU_RENAME = "重命名",
    MENU_PIN = "置顶页面",
    MENU_UNPIN = "取消置顶",
    MENU_DUPLICATE = "复制页面",
    MENU_MOVE_UP = "上移",
    MENU_MOVE_DOWN = "下移",
    MENU_SCOPE_CHAR = "切换为仅当前角色",
    MENU_SCOPE_ACCOUNT = "切换为账号共享",
    MENU_DELETE = "删除页面",

    -- Dialogs
    CONFIRM_DELETE_TITLE = "确认删除页面",
    CONFIRM_DELETE_MSG = "确定要删除页面“%s”吗？此操作无法撤销。",
    RENAME_TITLE = "重命名页面",
    BTN_CONFIRM = "确定",
    BTN_CANCEL = "取消",
    BTN_CLOSE = "关闭",
    BTN_COPY_ALL = "全选复制 (Ctrl+C)",
    BTN_CLEAR = "清空日志",
    BTN_RUN_TEST = "运行自检",
    BTN_TOGGLE_DEBUG = "调试模式",

    -- Quick Insert Bar
    QI_TARGET = "目标",
    QI_MOUSEOVER = "鼠标指向",
    QI_AURAS = "自身/目标光环",
    QI_QUESTS = "已接任务",
    QI_PARTY = "小队/团队",
    QI_LOCATION = "当前位置",
    QI_WAYPOINT = "地图图钉",
    QI_RECENT = "近期遇到",
    QI_INSERT_ALL_PARTY = "一键插入全队",

    -- Status & Notices
    STATUS_CHARS = "%d / %d 字",
    STATUS_ITEMS = "完成 %d / %d",
    STATUS_SAVED = "已保存 %s",
    STATUS_FORMAT = "格式: %s",
    STATUS_DEBUG_ON = "[调试中]",
    STATUS_READONLY = "当前页面已锁定（只读）",
    STATUS_COMBAT_SECRET = "战斗中数据受限（Secret Value），脱战后可抓取",
    STATUS_NO_TARGET = "当前没有选中目标",
    STATUS_NO_MOUSEOVER = "当前没有鼠标指向单位",
    STATUS_NO_LOCATION = "无法获取当前地图位置",
    STATUS_NO_WAYPOINT = "当前未设置地图图钉",
    STATUS_NO_HOVER = "未检测到最近悬停的提示框信息",
    STATUS_NO_AURAS = "未读取到可用光环信息",
    STATUS_NO_QUESTS = "当前任务日志中没有已接任务",
    STATUS_NO_PARTY = "当前不在小队或团队中",
    STATUS_NO_RECENT = "近期实体缓存为空",
    STATUS_TEXT_LIMIT = "已达到单页文本软上限（%d 字符），建议新建页面",
    STATUS_ITEM_LIMIT = "已达到单页清单上限（%d 条），建议新建页面",
    STATUS_CAPTURED = "已插入: %s",
    STATUS_MAP_CAPTURED = "已插入地图坐标: %s",
    STATUS_ERROR_NOTICE = "捕获到 %d 条异常 - 点击[诊断]或输入 /wn dump 复制反馈",

    -- Slash Commands & Help
    HELP_HEADER = "wownote 可用命令:",
    HELP_TOGGLE = "/wn - 打开或关闭主窗口",
    HELP_NEW = "/wn new [标题] - 新建一页笔记",
    HELP_DIAG = "/wn diag - 打开诊断与日志面板",
    HELP_DUMP = "/wn dump - 打开可一键复制的排错报告",
    HELP_DEBUG = "/wn debug [on|off] - 开启或关闭调试模式",
    HELP_TEST = "/wn test - 运行游戏内 API 与模块自检",
    HELP_RESETPOS = "/wn resetpos - 重置主窗口位置与大小",
    DEBUG_ENABLED = "调试模式已开启（日志级别 = DEBUG）。遇到问题请运行 /wn dump 复制报告反馈。",
    DEBUG_DISABLED = "调试模式已关闭（日志级别 = INFO）。",
    POS_RESET = "主窗口位置与大小已重置。",

    -- Minimap Tooltip
    MINIMAP_TITLE = "wownote 记事本",
    MINIMAP_LEFT = "左键：打开 / 关闭记事本",
    MINIMAP_RIGHT = "右键：打开诊断 / 调试面板",
    MINIMAP_DRAG = "拖拽：移动小地图按钮",

    -- Diagnostics Window
    DIAG_TITLE = "wownote 诊断日志与问题反馈",
    DIAG_HINT = "点击“全选复制”后按 Ctrl+C 复制全部内容，粘贴发送给开发者即可快速定位问题。",
    DIAG_TAB_DUMP = "问题反馈报告 (可复制)",
    DIAG_TAB_LOGS = "实时日志",
    DIAG_TAB_ERRORS = "仅异常记录",

    -- Settings
    SETTINGS_TITLE = "wownote 设置",
    SET_OPEN_MODE = "打开时默认显示:",
    SET_OPEN_CREATED = "最新创建页",
    SET_OPEN_UPDATED = "最近编辑页",
    SET_OPEN_VIEWED = "上次浏览页",
    SET_REALM_NAME = "插入玩家名时附带服务器名",
    SET_NPC_COORDS = "插入 NPC 时附带地图与坐标",
    SET_DEBUG_MODE = "开启调试模式（记录详细日志）",

    -- Keybindings
    BINDING_HEADER_WOWNOTE = "wownote 记事本",
    BINDING_NAME_WOWNOTE_TOGGLE = "打开/关闭 wownote 主窗口",
    BINDING_NAME_WOWNOTE_CAPTURE_HOVER = "抓取当前悬停提示框信息",
    BINDING_NAME_WOWNOTE_NEW_PAGE = "新建笔记页面",
    BINDING_NAME_WOWNOTE_DIAG = "打开 wownote 诊断与反馈窗口",
}

for k, v in pairs(zhCN) do
    L[k] = v
end
ns.L = L

if _G then
    _G.BINDING_HEADER_WOWNOTE = L.BINDING_HEADER_WOWNOTE
    _G.BINDING_NAME_WOWNOTE_TOGGLE = L.BINDING_NAME_WOWNOTE_TOGGLE
    _G.BINDING_NAME_WOWNOTE_CAPTURE_HOVER = L.BINDING_NAME_WOWNOTE_CAPTURE_HOVER
    _G.BINDING_NAME_WOWNOTE_NEW_PAGE = L.BINDING_NAME_WOWNOTE_NEW_PAGE
    _G.BINDING_NAME_WOWNOTE_DIAG = L.BINDING_NAME_WOWNOTE_DIAG
end

return L
