# wownote 详细设计文档（World of Warcraft: Forever 1.60.1）

本文档为面向《魔兽世界：无限》（World of Warcraft: Forever）**1.60.1（Interface: 16001）** 客户端的记事本插件 **wownote** 的详细设计方案。

## 1. 目标环境与核心技术约束

* **目标版本与部署路径**：适配 `Interface: 16001`，安装目录为 `World of Warcraft/_forever_/Interface/AddOns/wownote/`。
* **现代 API 架构**：无限服基于现代零售端引擎 API 运行，需使用 `C_Spell`、`C_UnitAuras`、`C_Map`、`C_QuestLog`、`C_Item`、`C_Container`、`TooltipDataProcessor` 等命名空间 API，避免旧版 Classic 废弃全局函数。
* **战斗限制与 Secret Value 防护**：无限服在战斗中会限制插件读取部分单位名称、光环及状态（可能返回 Secret Value）。所有实时信息抓取必须经过统一防护层（`SecretGuard`），确保战斗中使用快捷插入时零 Lua 报错、零安全污染（Taint）。
* **零 Taint 挂钩规范**：严禁覆盖暴雪原生全局函数；所有链接拦截与提示框读取统一通过 `hooksecurefunc` 和 `TooltipDataProcessor.AddTooltipPostCall` 实现。

## 2. 功能与交互设计

### 2.1 主窗口与多页导航

* **打开入口**：支持斜杠命令 `/wn`、`/wownote`（含子命令 `/wn new`、`/wn diag`、`/wn dump`、`/wn test`、`/wn resetpos`），提供轻量可拖拽小地图按钮，并在 `Bindings.xml` 中注册可自定义快捷键。
* **默认展示逻辑**：打开主窗口时默认定位并显示**最新的一页**（默认按创建时间最新；支持在设置中切换为“最近编辑页”或“上次浏览页”）。首次使用且无任何页面时，自动初始化第 1 页。
* **双栏可调布局**（暗色扁平风格，支持拖拽移动、右下角自由缩放、位置持久化）：
  * **左侧页面导航栏**：顶部提供 `+ 新建页面` 按钮和全局搜索框（200ms 防抖，同时匹配页面标题、正文及多选框条目）；下方为可滚动的页面按钮列表，每个按钮展示页面标题、记录类型图标（文档/清单）、置顶标记及多选框完成进度角标（如 `3/8`）。点击按钮直接跳转对应页面；右键弹出菜单支持**重命名、置顶/取消置顶、复制页面、上移/下移、删除页面**（删除需二次确认弹窗）。
  * **右侧编辑工作区**：顶部为可编辑标题栏、模式切换按钮（`普通记录` / `多选框`）、快捷插入栏开关与锁定/只读开关；中部为快插工具条与正文/清单编辑区；底部状态栏展示字数或完成进度、最后保存时间及当前快插格式状态。

### 2.2 双模式记录与互转

* **普通记录模式（Text）**：基于 `ScrollFrame` + 多行 `EditBox`，支持超长内容平滑滚动、光标处精准插入与本地撤销栈（Undo，保留最近 20 次编辑快照）。支持工具栏一键切换**插入格式**：纯名称（如 `[风剑]`）或游戏原生可点击超链接（带着色与悬浮提示）。
* **多选框记录模式（Checklist）**：条目化清单视图，每行包含勾选框、单行可编辑输入框（同样支持焦点快插）、上下排序与单行删除按钮。底部常驻“新增条目”输入框，按 `Enter` 立即追加并保持焦点便于连续录入；顶部提供\*\*“全部取消勾选”**（方便每周团本 CD/日常任务清单循环复用）、**“隐藏已完成”**、**“已完成自动沉底”**与**“清空已完成”\*\*。
* **双模式无损互转**：
  * `普通记录 -> 多选框`：按换行符拆分非空行生成条目，若行首包含 `[x] ` 或 `[ ] ` 则自动还原勾选状态。
  * `多选框 -> 普通记录`：将条目序列化为 `[x] 内容` / `[ ] 内容` 的纯文本行，确保反复切换不丢失数据。

### 2.3 便捷信息捕获与点击插入体系

针对游戏内不同来源的实体，设计三层互补的录入机制，确保玩家无需手动敲字或切出游戏：

| 目标信息 | 原生 Shift+点击拦截 | 一键快插栏 / 弹出选择器 | 悬停抓取（Tooltip 热键） |
| :--- | :--- | :--- | :--- |
| **物品名称 / 链接** | 背包、银行、装备栏、商人、拍卖行、战利品、聊天框 | 近期交互物品缓存列表 | 悬停任意物品图标按快插热键 |
| **任务名称 / 链接** | 任务日志、右侧任务追踪器 | `[已接任务]` 弹出列表（支持过滤） | 悬停任务提示框按快插热键 |
| **玩家名称** | 聊天框玩家名、好友/公会/团队列表 | `[目标]`、`[鼠标指向]`、`[小队/团队]` 列表（支持一键插入全队） | 悬停玩家模型或头像框按快插热键 |
| **NPC / 怪物名称** | 不支持原生 Shift+点击 | `[目标]`、`[鼠标指向]`（可选附带当前区域与坐标） | 悬停 NPC 模型或名条按快插热键 |
| **技能 / 法术名称** | 法术书、专业制造列表 | 近期悬停技能缓存列表 | 悬停动作条、天赋、法术书按快插热键 |
| **Buff / Debuff 名称** | 不支持原生 Shift+点击 | `[自身/目标光环]` 弹出列表（`C_UnitAuras` 实时读取） | 悬停右上角 Buff 栏或框体光环按快插热键 |
| **地图与坐标** | 不支持原生 Shift+点击 | `[当前位置]`（自动读取地图+子区域+坐标，副本内自动降级无坐标）；支持读取地图图钉 `C_Map.GetUserWaypoint()` | 打开世界地图时，通过地图栏快捷按钮或 `Ctrl+Shift+点击` 抓取鼠标指向区域与坐标 |

#### 核心机制实现细节

1. **原生 Shift+点击拦截（`LinkHook.lua`）**：当 `wownote` 任意输入框处于编辑焦点时，通过 `hooksecurefunc("ChatEdit_InsertLink", ...)` 与 `hooksecurefunc("HandleModifiedItemClick", ...)` 捕获链接，按当前设置的“纯文本/游戏链接”格式插入光标处，避免文本误输入到聊天框。
2. **悬停热键抓取（`TooltipCapture.lua`）**：利用 `TooltipDataProcessor.AddTooltipPostCall` 监听 `Unit`、`Spell`、`UnitAura`、`Item`、`Quest` 五类提示框数据，在内存中仅缓存最近 1 条悬停目标的结构化元数据，并同步推入一个容量为 15 的“近期实体环形缓存”。玩家鼠标悬停在**动作条技能、Buff 图标、NPC 或物品**上按下绑定热键（如 `Alt+C`）即可直接写入当前编辑页；即使关闭了界面或离开了目标，也可从“近期遇到”下拉列表中点击补录。
3. **焦点保持与光标精准插入**：由于点击顶部快插按钮会导致输入框瞬间失焦，编辑器会在 `OnEditFocusLost` 时记录 `lastFocusedEditBox` 与 `lastCursorPos`；点击任意快插项时自动恢复焦点与光标位，调用 `editBox:Insert(text)` 插入内容，保持连续录入体验。

## 3. 模块架构与目录结构

| 目录 / 文件 | 核心职责 |
| :--- | :--- |
| `wownote.toc` / `Bindings.xml` | 声明 `Interface: 16001`、持久化变量 `WowNoteDB` / `WowNoteCharDB` 与快捷键绑定 |
| `Locales/zhCN.lua`, `enUS.lua` | 国际化文案表，默认简体中文，英文兜底 |
| `Core/Init.lua` | 插件命名空间、全局常量、轻量内部事件总线（`EventBus`） |
| `Core/SecretGuard.lua` | 12.0/1.60.1 Secret Value 检测（`issecretvalue`）与安全读取封装 |
| `Core/RingBuffer.lua` | 定长环形缓冲区，供诊断日志与近期交互实体缓存复用 |
| `Core/Logger.lua` | 5 级日志系统（`ERROR`/`WARN`/`INFO`/`DEBUG`/`TRACE`），支持 `/wn diag` 查看与登出落盘 |
| `Core/Storage.lua` | `SavedVariables` 初始化、Schema 版本迁移、角色/账号范围隔离与防抖保存 |
| `Core/NoteManager.lua` | 页面与多选框条目的 CRUD、置顶与时间排序、全文搜索、双模式互转与 Undo 栈 |
| `Capture/LinkHook.lua` | 挂钩 `ChatEdit_InsertLink` 等原生 Shift+点击链接事件 |
| `Capture/TooltipCapture.lua` | 基于 `TooltipDataProcessor` 的技能/Buff/NPC/物品/任务悬停捕获与近期缓存 |
| `Capture/ContextProvider.lua` | 封装目标、鼠标指向、自身/目标光环、任务日志、队伍成员与当前地图坐标读取 |
| `Capture/MapCapture.lua` | 世界地图当前鼠标点坐标与玩家图钉（UserWaypoint）提取 |
| `UI/Theme.lua`, `MainFrame.lua` | 统一样式配置、主窗口拖拽/缩放、状态栏与 Esc 键行为管理 |
| `UI/Sidebar.lua` | 左侧页面导航栏、按钮控件池、搜索框与右键上下文菜单 |
| `UI/TextEditor.lua`, `ChecklistEditor.lua` | 普通文本编辑器与多选框行池化编辑器 |
| `UI/QuickInsertBar.lua`, `Dialogs.lua`, `MinimapButton.lua` | 顶部快插条、弹出选择器（Popover）、删除确认/重命名弹窗及小地图按钮 |
| `tests/mock_wow_api.lua`, `run_tests.lua` | 离线 WoW 1.60.1 API 模拟器（含 Secret Value 注入）与自动化单元测试套件 |

## 4. 数据模型与持久化设计

采用\*\*账号级为主（`WowNoteDB`）+ 角色级辅助（`WowNoteCharDB`）\*\*的双存储结构：页面默认账号共享（方便大小号查看通用攻略与材料表），同时支持将单个页面标记为 `scope = "char"` 仅当前角色可见；窗口坐标、大小与展开状态存于角色级配置。

```lua
WowNoteDB = {
    schemaVersion = 1,
    settings = {
        defaultOpenMode = "latest_created", -- "latest_created" | "latest_updated" | "last_viewed"
        insertFormat = "plain",             -- "plain" (纯名称) | "link" (原生超链接)
        includeRealmName = false,           -- 玩家名是否附带服务器名
        includeCoordsOnNpc = true,          -- 插入 NPC 时是否附带地图与坐标
        completedAtBottom = false,          -- 多选框已完成项是否自动沉底
        hideCompleted = false,              -- 是否隐藏已完成项
        logLevel = "INFO",                  -- 诊断日志级别
    },
    pages = {
        ["p_1766022000_1"] = {
            id = "p_1766022000_1",
            title = "熔火之心备战清单",
            mode = "checklist",             -- "text" | "checklist"
            pinned = false,
            createdAt = 1766022000,
            updatedAt = 1766022150,
            text = "",
            items = {
                { id = "i_1", text = "准备 [强效火焰防护药水] x5", checked = false, updatedAt = 1766022100 },
                { id = "i_2", text = "对话 [洛索斯·天痕] (黑石山 42.1, 61.5)", checked = true, updatedAt = 1766022150 },
            },
        },
    },
    pageOrder = { "p_1766022000_1" },
    lastDiagLogs = {},                      -- PLAYER_LOGOUT 时持久化最近诊断日志
}
```

## 5. 性能优化、异常处理与测试策略

* **控件池化与零轮询**：左侧页面按钮、多选框条目行与弹出选择器列表均采用对象池（`FramePool`）复用，切换页面或删改条目时不重复创建 Frame；完全由事件驱动，不使用 `OnUpdate` 轮询。
* **边界限制与防抖**：单页文本软上限 16,000 字符、单页清单上限 200 条（超限时友好提示新建页面）；搜索采用 200ms 防抖，输入同步与 Undo 快照采用 500ms 防抖。
* **战斗态与 Secret Value 降级**：调用 `UnitName`、`UnitGUID`、`C_UnitAuras.GetAuraDataByIndex` 及读取 Tooltip 数据前均通过 `SecretGuard.SafeString` 校验；若处于战斗且返回值受保护，跳过异常并在状态栏给出非侵入式提示（如“战斗中光环数据受限，脱战后可抓取”）。
* **可观测性与验证**：
  * **诊断日志**：500 条定长环形缓冲，支持 `/wn diag` 实时查看及 `/wn dump` 导出，登出自动写入 `WowNoteDB.lastDiagLogs`。
  * **游戏内自检（`/wn test`）**：在真实客户端中检测 `C_Map`、`C_UnitAuras`、`C_Spell`、`C_QuestLog`、`TooltipDataProcessor` 和 `SecretGuard` 的可用性并输出结果。
  * **离线单元测试（`lua tests/run_tests.lua`）**：覆盖 `NoteManager`（增删改查、置顶排序、搜索、双模式互转、Undo）、`RingBuffer`、`SecretGuard`（含 Secret Value 异常模拟）及信息格式化捕获逻辑。