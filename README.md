# wownote

> **中文** | [English](#english-documentation)

面向《魔兽世界：无限》（World of Warcraft: Forever **1.60.1 / Interface: 16001**）打造的轻量、高可靠、零 Taint 游戏内多页记事本与清单插件。

---

## 目录（中文）

- [核心特性](#核心特性)
- [安装方式](#安装方式)
- [快速上手与入口](#快速上手与入口)
- [功能详解](#功能详解)
  - [1. 多页管理与双模式无损互转](#1-多页管理与双模式无损互转)
  - [2. 三层快捷信息捕获与点击插入](#2-三层快捷信息捕获与点击插入)
  - [3. 导出为 TXT（默认 `note.txt`）](#3-导出为-txt默认-notetxt)
  - [4. 加密分享与免复制一键导入](#4-加密分享与免复制一键导入)
  - [5. 调试模式、内存监控与问题反馈](#5-调试模式内存监控与问题反馈)
- [斜杠命令一览](#斜杠命令一览)
- [快捷键绑定](#快捷键绑定)
- [常见问题（FAQ）](#常见问题faq)
- [开发者与离线测试](#开发者与离线测试)

---

## 核心特性

- **现代 1.60.1 API & 战斗态零报错**：全面采用 `C_Map`、`C_UnitAuras`、`C_Spell`、`C_QuestLog`、`C_Item`、`TooltipDataProcessor`、`C_ChatInfo` 等现代命名空间 API，内置 `SecretGuard` 防护层自动拦截战斗中的 Secret Value，零 Lua 报错、零安全污染（Taint）。
- **多页导航 + 账号/角色双存储**：默认账号共享（方便大小号通用攻略与材料清单），右键单页可随时切换为「仅当前角色可见」；支持置顶、复制、排序、200ms 防抖全文搜索与二次确认删除。
- **普通记录 ↔ 多选框清单无损互转**：按行自动识别 `[x] ` / `[ ] ` 状态，反复切换不丢数据；支持 20 步撤销（Undo）、只读锁定、全部取消勾选（适合每周团本 CD 复用）、隐藏已完成与已完成沉底。
- **三层实体快捷抓取**：Shift+点击原生链接拦截 + 顶部一键快插栏 + 悬停热键抓取（物品/技能/光环/任务/玩家/NPC/队伍/地图坐标/图钉），并保留 15 条「近期遇到」缓存。
- **导出 TXT 与加密分享免复制直传**：支持单页/全页导出纯文本 `note.txt`，以及纯 Lua 加密分享（`!WN1!...!`）+ 游戏内插件频道自动分片直传，接收方无需复制，点击聊天链接即可一键预览、插入光标处或另存为新页。
- **极低内存与 GC 优化**：UI 懒加载、列表与清单行控件池化（零刷新闭包）、热路径零分配、非当前页 Undo 栈自动裁剪，内置 `/wn mem` 内存诊断。

---

## 安装方式

1. 将整个 `wownote` 文件夹复制到客户端插件目录：
   ```text
   World of Warcraft\_forever_\Interface\AddOns\wownote\
   ```
2. 确认目录内直接包含 `wownote.toc`、`Bindings.xml`、`Core\`、`Capture\`、`UI\`、`Locales\` 等文件。
3. 重启游戏或在游戏内输入 `/reload` 重载界面，角色选择界面确认勾选 `wownote`。

---

## 快速上手与入口

- **斜杠命令**：聊天框输入 `/wn` 或 `/wownote` 打开/关闭主窗口。
- **小地图按钮**：
  - **左键**：打开 / 关闭主窗口
  - **右键**：直接打开「诊断日志与问题反馈」窗口
  - **按住左键拖拽**：绕小地图边缘自由调整位置
- **自定义快捷键**：`Esc → 选项 → 按键绑定 → 插件 → wownote 记事本`。
- **关闭窗口**：点击右上角 `X` 或按 `Esc`（若光标在输入框内，首次按 `Esc` 退出输入焦点，再次按 `Esc` 关闭窗口）。

---

## 功能详解

### 1. 多页管理与双模式无损互转

- **左侧页面栏**：
  - 点击 **`+ 新建页面`** 创建新页；顶部搜索框支持实时匹配**页面标题、正文和清单条目**。
  - 页面按钮显示类型图标（`[T]` 普通文本 / `[V]` 清单）、置顶星标 `*`、角色专属标记 `[C]` 及清单完成进度角标（如 `3/8`）。
  - **右键页面按钮**可进行：重命名、置顶/取消置顶、复制页面、上移/下移、切换账号共享/仅当前角色、删除页面（带确认弹窗）。
- **右侧工作区顶栏**：
  - **标题输入框**：直接编辑当前页标题，回车或失焦自动保存。
  - **模式切换（`普通记录` / `多选框`）**：
    - `普通记录 → 多选框`：按非空行拆分，自动识别行首 `[x] `（已勾选）与 `[ ] `（未勾选）。
    - `多选框 → 普通记录`：自动序列化为 `[x] 内容` / `[ ] 内容`，反复互转无损。
  - **插入格式切换（`纯名称` / `游戏链接`）**：一键决定快插和 Shift+点击插入的是 `[风剑]` 纯文本，还是可点击/悬停预览的原生游戏超链接。
  - **快插栏开关**、**撤销（Undo，最多 20 步）**、**锁定/可编辑（只读防误改）**。
- **多选框清单专属功能**：
  - 底部常驻「输入新条目」框，按 `Enter` 立即追加并保持焦点，方便连续录入。
  - 顶部提供 **全部取消勾选**、**隐藏已完成**、**已完成沉底**、**清空已完成**。
  - 每行支持直接点击编辑（同样支持 Shift+点击与快插）、上下调整顺序与单行删除。
- **默认打开页设置**：点击右上角 **「设置」**，可在「最新创建页 / 最近编辑页 / 上次浏览页」间自由切换，并可配置玩家名是否带服务器名、NPC 是否自动附带当前地图与坐标。

---

### 2. 三层快捷信息捕获与点击插入

无论在普通文本模式还是多选框模式下，光标失焦点击快插按钮时会自动恢复原焦点与光标位精准插入：

| 捕获方式 | 支持内容与用法 |
| :--- | :--- |
| **原生 Shift+点击拦截** | 当光标位于 `wownote` 任意输入框时，`Shift+点击` 背包/银行/装备/商人/拍卖行/聊天框中的物品、法术书技能、任务日志任务、聊天框/好友列表玩家名，直接插入光标处而不发送到聊天框。 |
| **顶部一键快插栏** | **`目标`**、**`鼠标指向`**（NPC 可自动附带坐标）、**`自身/目标光环`**（弹窗筛选 Buff/Debuff）、**`已接任务`**（弹窗搜索过滤）、**`小队/团队`**（支持单人或**一键插入全队**）、**`当前位置`**（副本内自动降级无坐标）、**`地图图钉`**（读取当前 Map Pin）、**`近期遇到`**（最近 15 条交互实体缓存）。 |
| **悬停热键抓取** | 在按键绑定中为「抓取当前悬停提示框信息」设置热键（如 `Alt+C`）。鼠标悬停在动作条技能、右上角 Buff/Debuff、物品图标、NPC 或任务上按下热键即可直接写入当前页（即使主窗口关闭也能后台追加）。 |
| **世界地图坐标抓取** | 打开世界地图后，点击地图右上角 **`wownote`** 按钮插入地图图钉或当前位置；或在地图上按住 **`Ctrl+Shift+左键点击`** 任意位置，直接抓取鼠标指向区域与精确坐标（不影响原生右键缩小地图）。 |

> 提示：战斗中若目标或光环数据受暴雪 Secret Value 限制，插件会自动跳过异常并在状态栏温和提示“战斗中数据受限，脱战后可抓取”。

---

### 3. 导出为 TXT（默认 `note.txt`）

点击主窗口顶栏 **「导出TXT」** 或输入 `/wn export page`（本页） / `/wn export all`（全部页面）：

1. 选择 **仅导出本页** 或 **导出全部页面**，可自定义文件名（默认 `note.txt`）。导出的纯文本会自动清理 WoW 颜色与超链接代码，在记事本中阅读清晰整洁。
2. 提供两种保存方式（受魔兽客户端沙盒限制，插件无法在游戏内直接写任意磁盘文件）：
   - **方式 A（即时复制）**：点击 **「全选复制 (Ctrl+C)」**，直接粘贴到任意文本编辑器保存。
   - **方式 B（一键生成插件目录下的 `note.txt`）**：
     1. 点击 **「写入 note.txt 导出缓存」**；
     2. 在游戏内输入 `/reload`（或小退/退出游戏）让客户端保存 `SavedVariables`；
     3. 双击插件目录 `Interface\AddOns\wownote\` 下的 **`export_note.bat`**，脚本会自动提取并生成 UTF-8 编码的 **`wownote\note.txt`**！

---

### 4. 加密分享与免复制一键导入

针对游戏内外不同分享场景，提供三种无缝互通的方式：

#### 方式一：游戏内一键直传（推荐，支持超长攻略，对方无需复制）
1. 点击主窗口顶栏 **「加密分享」**（或 `/wn share`）。
2. 在弹窗下方 **「游戏内直传」** 栏中输入对方玩家名（留空则自动读取当前选中的玩家目标），点击 **「密语发送」**、**「发小队」**、**「发团队」** 或 **「发公会」**。
3. 插件自动使用 RC4-drop256 + 随机盐 + Adler-32 校验加密，并通过官方插件频道（`WOWNOTE1`）自动分片发送（不受聊天框 255 字节限制，不刷屏）。
4. **对方（已安装 `wownote`）** 聊天框会直接收到一条可点击的蓝色链接：
   `[wownote] 收到来自 XXX 的笔记分享：[wownote分享: 标题]（点击直接导入）`
5. 对方点击链接即可弹出预览窗，一键选择 **「插入到光标处」** 或 **「另存为新页面」**（若含 `[x] ` / `[ ] ` 会自动转为多选框清单页）。

#### 方式二：直接粘贴 `!WN1!...!` 到普通聊天框 → 自动变身可点击链接
- 若你将复制出来的 `!WN1!...!` 加密串直接发在了密语/小队/团队/公会/说等聊天频道中，接收方的 `wownote` 会自动识别并在本地将其替换为**可点击的蓝色分享链接**，同样**无需复制**，点击即可导入！

#### 方式三：跨游戏分享（QQ / 微信 / Discord / 论坛）
- **发送方**：点击 **「加密分享」** → `Ctrl+C` 复制 `!WN1!...!` 字符串发送给好友。
- **接收方**：在 `wownote` 中将光标定位到目标位置 → 点击顶栏 **「解密导入」**（或 `/wn import`）→ `Ctrl+V` 粘贴 → 点击 **「解密并插入光标处」**。

---

### 5. 调试模式、内存监控与问题反馈

如果在使用中遇到任何异常或兼容问题，可按以下流程一键采集排错报告反馈给开发者：

1. 输入 **`/wn debug on`**（或在「诊断」/「设置」窗口开启调试模式），此时状态栏会显示 `[调试中]` 并记录详细的 `DEBUG` 级运行日志。
2. 复现问题；若发生 Lua 异常，所有事件与回调均由 `SafeCall` 安全捕获，主窗口「诊断」按钮会红框高亮显示异常计数，且日志会在登出或报错时自动持久化。
3. 输入 **`/wn test`** 运行游戏内 API 与模块自检（检测 `C_Map`、`C_UnitAuras`、`C_Spell`、`C_QuestLog`、`TooltipDataProcessor`、`SecretGuard` 等）。
4. 输入 **`/wn dump`**（或右键小地图按钮）打开诊断反馈窗口，点击 **「全选复制 (Ctrl+C)」** 即可复制完整报告（含客户端版本/Build、战斗态、Secret Value 拦截数、内存与对象池状态、自检结果、异常堆栈与最近日志；**不包含你的私密笔记正文**）。
5. 输入 **`/wn mem`** 可随时在聊天框查看当前插件内存占用、Undo 快照数及 UI 对象池复用统计。

---

## 斜杠命令一览

| 命令 | 说明 |
| :--- | :--- |
| `/wn` 或 `/wownote` | 打开 / 关闭主窗口 |
| `/wn new [标题]` | 新建一页笔记并立即打开 |
| `/wn export [page\|all]` | 打开 TXT 导出窗口（默认导出当前页，`all` 导出全部） |
| `/wn share` | 打开加密分享导出窗口（支持复制与游戏内直传） |
| `/wn import` | 打开解密导入窗口（粘贴后解密插入光标处） |
| `/wn diag` | 打开实时诊断日志面板 |
| `/wn dump` | 打开可一键全选复制的排错反馈报告 |
| `/wn debug [on\|off]` | 开启 / 关闭调试模式（不带参数则切换开关） |
| `/wn test` | 运行游戏内 1.60.1 API 与核心模块自检 |
| `/wn mem` | 查看当前插件内存占用与对象池状态 |
| `/wn resetpos` | 重置主窗口位置与大小 |
| `/wn help` | 显示帮助列表 |

---

## 快捷键绑定

在游戏内 `Esc → 选项 → 按键绑定 → 插件 → wownote 记事本` 中可自由绑定：

- **打开/关闭 wownote 主窗口**
- **抓取当前悬停提示框信息**
- **新建笔记页面**
- **打开 wownote 诊断与反馈窗口**

---

## 常见问题（FAQ）

**Q：为什么点完「导出TXT」后没有立刻在插件文件夹看到 `note.txt`？**  
A：魔兽世界客户端沙盒严格禁止 Lua 插件直接向磁盘写任意文件。请点击弹窗中的「写入 note.txt 导出缓存」，执行 `/reload`（或小退），再双击 `Interface\AddOns\wownote\export_note.bat` 即可生成 `note.txt`；或者直接按 `Ctrl+C` 复制保存。

**Q：发送给队友的笔记很长，用聊天框发会截断怎么办？**  
A：请使用「加密分享」弹窗底部的 **游戏内直传（密语/小队/团队/公会）** 按钮，它通过插件通道自动分片发送，不受聊天框 255 字节限制，对方直接点击聊天链接即可导入。

**Q：单页容量有上限吗？**  
A：为保证流畅度与低内存，单页文本软上限为 **16,000 字符**，单页清单上限为 **200 条**，超限时状态栏会提示建议新建页面。

---

## 开发者与离线测试

插件附带完整的 WoW 1.60.1 离线 API 模拟器（含 Secret Value 代理注入）与自动化单元测试套件：

```bash
lua tests/run_tests.lua
```

---
---

<a id="english-documentation"></a>

# wownote (English Documentation)

> [中文文档](#wownote) | **English**

A lightweight, taint-free, multi-page in-game notepad and checklist addon built for **World of Warcraft: Forever (1.60.1 / Interface: 16001)**.

---

## Table of Contents (English)

- [Key Features](#key-features)
- [Installation](#installation)
- [Quick Start](#quick-start)
- [Feature Guide](#feature-guide)
  - [1. Multi-Page Navigation & Lossless Mode Switching](#1-multi-page-navigation--lossless-mode-switching)
  - [2. Three-Layer Quick Entity Capture](#2-three-layer-quick-entity-capture)
  - [3. Export to TXT (`note.txt`)](#3-export-to-txt-notetxt)
  - [4. Encrypted Sharing & Zero-Copy In-Game Transfer](#4-encrypted-sharing--zero-copy-in-game-transfer)
  - [5. Debug Mode, Memory Monitoring & Bug Reports](#5-debug-mode-memory-monitoring--bug-reports)
- [Slash Commands](#slash-commands)
- [Keybindings](#keybindings)
- [FAQ](#faq)
- [Development & Offline Unit Tests](#development--offline-unit-tests)

---

## Key Features

- **Modern 1.60.1 APIs & Combat Secret Value Protection**: Built on `C_Map`, `C_UnitAuras`, `C_Spell`, `C_QuestLog`, `C_Item`, `TooltipDataProcessor`, and `C_ChatInfo`. All live queries pass through `SecretGuard` (`issecretvalue` + `pcall`) for zero Lua errors and zero taint in combat.
- **Account & Character Scoped Pages**: Pages default to account-wide sharing (`WowNoteDB`) and can be switched per-page to character-only (`WowNoteCharDB`) via right-click context menu. Supports pinning, duplication, manual reordering, 200ms debounced full-text search, and delete confirmation.
- **Lossless Text ↔ Checklist Conversion**: Converts seamlessly between multi-line notes and interactive checklists using `[x] ` / `[ ] ` markers without losing data. Includes a 20-step Undo stack, read-only page lock, Uncheck All (great for weekly raid lockouts), Hide Completed, and Move Completed to Bottom.
- **Three-Layer Entity Capture**: Native `Shift+Click` hyperlink interception + Quick Insert toolbar + Tooltip hover capture hotkey + World Map `Ctrl+Shift+Click` coordinate capture, plus a 15-item Recent Entities ring buffer.
- **TXT Export & Zero-Copy Encrypted Sharing**: Export current page or all pages to `note.txt`, share encrypted `!WN1!...!` strings across chat apps, or send directly in-game via chunked addon messages so receivers simply click a chat link to preview and import—no copy/paste required.
- **Low Memory Footprint**: Lazy UI creation, pooled widgets with zero per-refresh closures, zero-allocation hot paths, inactive undo trimming, and `/wn mem` memory diagnostics.

---

## Installation

1. Copy the `wownote` folder into your WoW Forever AddOns directory:
   ```text
   World of Warcraft\_forever_\Interface\AddOns\wownote\
   ```
2. Verify that `wownote.toc`, `Bindings.xml`, `Core\`, `Capture\`, `UI\`, and `Locales\` sit directly inside `wownote\`.
3. Restart the client or run `/reload` in-game, and ensure `wownote` is enabled in the AddOns list.

---

## Quick Start

- **Slash Command**: Type `/wn` or `/wownote` to toggle the main window.
- **Minimap Button**:
  - **Left-Click**: Toggle main window
  - **Right-Click**: Open Diagnostics & Bug Report window
  - **Drag**: Reposition around the minimap border
- **Keybindings**: `Esc → Options → Keybindings → AddOns → wownote`.
- **Closing**: Click `X` or press `Esc` (if an input box is focused, the first `Esc` clears focus and the second closes the window).

---

## Feature Guide

### 1. Multi-Page Navigation & Lossless Mode Switching

- **Left Sidebar**:
  - Click **`+ New Page`** to create a page; use the search bar to filter across **titles, body text, and checklist items**.
  - Each entry shows its mode badge (`[T]` Text / `[V]` Checklist), pin star `*`, character-only tag `[C]`, and checklist progress (e.g., `3/8`).
  - **Right-Click** any page to Rename, Pin/Unpin, Duplicate, Move Up/Down, toggle Account Shared / Character Only, or Delete (with confirmation).
- **Right Workspace Header**:
  - Editable page title, **Text / Checklist** mode toggle, **Plain Name / Game Link** format toggle, Quick Insert Bar toggle, **Undo** (up to 20 snapshots), and **Lock / Editable** read-only switch.
- **Checklist Controls**:
  - Persistent bottom input box: press `Enter` to append an item and keep focus for rapid entry.
  - Top bar includes **Uncheck All**, **Hide Done**, **Done to Bottom**, and **Clear Done**.
- **Settings**: Click **Settings** in the title bar to choose the default page on open (`Newest Created`, `Recently Edited`, `Last Viewed`), toggle realm names on player captures, toggle NPC coordinates, or enable Debug Mode.

---

### 2. Three-Layer Quick Entity Capture

Clicking toolbar buttons automatically restores the previously focused edit box and cursor position:

| Method | Supported Entities & Usage |
| :--- | :--- |
| **Native Shift+Click Hook** | While any `wownote` input box is focused, `Shift+Click` items (bags, bank, equipment, vendor, AH, chat), spells, quests, or player names to insert directly at the cursor without sending to chat. |
| **Quick Insert Bar** | **`Target`**, **`Mouseover`** (optional coords for NPCs), **`Auras`** (player & target buffs/debuffs popover), **`Quests`** (filterable quest log popover), **`Party/Raid`** (single member or **Insert Whole Group**), **`Location`** (auto-degrades without coords inside instances), **`Waypoint`** (`C_Map.GetUserWaypoint`), and **`Recent`** (last 15 hovered/captured entities). |
| **Hover Tooltip Hotkey** | Bind **Capture Hovered Tooltip Entity** (e.g., `Alt+C`) in Keybindings. Hover over action bar spells, buffs/debuffs, items, NPCs, or quests and press the hotkey to insert—even when the main window is closed. |
| **World Map Coords** | Open the World Map and click the **`wownote`** button (top-right) to insert your map pin or current position, or **`Ctrl+Shift+Left-Click`** anywhere on the map to capture exact cursor coordinates (preserves native right-click zoom-out). |

---

### 3. Export to TXT (`note.txt`)

Click **`TXT`** in the title bar or run `/wn export page` / `/wn export all`:

1. Choose **Current Page** or **All Pages**, and optionally edit the output filename (default: `note.txt`). WoW color/hyperlink escape codes are stripped into clean readable text.
2. Because the WoW sandbox forbids addons from writing arbitrary files directly to disk, two options are provided:
   - **Instant Copy**: Click **Select All (Ctrl+C)** and paste into any editor.
   - **Generate `wownote\note.txt` Automatically**:
     1. Click **Save to note.txt Cache**;
     2. Run `/reload` (or log out) in-game so WoW flushes `SavedVariables`;
     3. Double-click **`export_note.bat`** inside `Interface\AddOns\wownote\` to write UTF-8 **`wownote\note.txt`** automatically.

---

### 4. Encrypted Sharing & Zero-Copy In-Game Transfer

Three ways to share notes securely with other players:

#### Option 1: In-Game Zero-Copy Transfer (Recommended for Long Notes)
1. Click **`Share`** in the title bar (or `/wn share`).
2. In the **In-Game Send** bar at the bottom, enter a player name (leave blank to use your current player target) and click **Whisper**, **Party**, **Raid**, or **Guild**.
3. The note is encrypted (4-byte random salt + RC4-drop256 + Adler-32 checksum + Base64) and automatically chunked over the official addon channel (`WOWNOTE1`), bypassing the 255-byte chat limit without spamming chat.
4. Receivers running `wownote` see a clickable blue link in chat:
   `[wownote] Received note from Player: [wownote Share: Title] (click to import)`
5. Clicking the link opens a preview dialog with **Insert at Cursor** and **Save as New Page** (automatically detects `[x] ` / `[ ] ` checklists).

#### Option 2: Auto-Linkified `!WN1!...!` in Normal Chat
- Even if someone pastes an encrypted `!WN1!...!` string directly into normal chat (Whisper/Party/Raid/Guild/Say), `wownote` automatically converts it locally into a clickable `|Haddon:wownote:...|h` link so receivers can click to import without needing a chat-copy addon.

#### Option 3: Out-of-Game Sharing (Discord / QQ / WeChat / Forums)
- **Sender**: Click **`Share`** → press `Ctrl+C` to copy the `!WN1!...!` string.
- **Receiver**: Place cursor in your note → click **`Import`** (or `/wn import`) → `Ctrl+V` → click **Decrypt & Insert at Cursor**.

---

### 5. Debug Mode, Memory Monitoring & Bug Reports

To diagnose an issue and share a structured bug report with the developer:

1. Run **`/wn debug on`** (or toggle Debug Mode in Diagnostics/Settings) to enable verbose `DEBUG` logging (`[DEBUG]` appears in the status bar).
2. Reproduce the issue. All handlers are wrapped in `SafeCall` (`xpcall`), automatically recording stack traces into an isolated error buffer and highlighting the **Debug** button in red.
3. Run **`/wn test`** to verify live 1.60.1 API availability and core module health.
4. Run **`/wn dump`** (or right-click the minimap button) and click **Select All (Ctrl+C)** to copy the complete diagnostic report (client build/TOC, combat state, Secret Value block stats, memory/pool metrics, self-test output, stack traces, and recent logs — **private note contents are never included**).
5. Run **`/wn mem`** anytime to check addon memory usage, undo snapshots, and frame pool reuse stats.

---

## Slash Commands

| Command | Description |
| :--- | :--- |
| `/wn` or `/wownote` | Toggle main window |
| `/wn new [title]` | Create a new page and open it |
| `/wn export [page\|all]` | Open TXT export dialog (`page` or `all`) |
| `/wn share` | Open encrypted share & in-game send dialog |
| `/wn import` | Open decrypt & insert-at-cursor dialog |
| `/wn diag` | Open live diagnostic log viewer |
| `/wn dump` | Open copyable bug report & diagnostic dump |
| `/wn debug [on\|off]` | Enable, disable, or toggle Debug Mode |
| `/wn test` | Run in-game API & module self-test |
| `/wn mem` | Print addon memory usage & pool stats |
| `/wn resetpos` | Reset main window position and size |
| `/wn help` | Print command help |

---

## Keybindings

Configurable under `Esc → Options → Keybindings → AddOns → wownote`:

- **Toggle wownote Window**
- **Capture Hovered Tooltip Entity**
- **Create New Note Page**
- **Open wownote Diagnostics**

---

## FAQ

**Q: Why doesn't `note.txt` appear immediately after clicking Export TXT?**  
A: WoW's Lua sandbox blocks direct arbitrary file writes. Click **Save to note.txt Cache**, run `/reload` (or log out), then double-click `export_note.bat` in `Interface\AddOns\wownote\` to generate `note.txt`—or simply press `Ctrl+C` to copy immediately.

**Q: What if my shared note is longer than 255 characters?**  
A: Use the **Whisper / Party / Raid / Guild** buttons at the bottom of the **Share** dialog. It automatically splits the encrypted payload into addon-channel chunks with no 255-byte limit, and receivers click the chat link to import.

**Q: Are there per-page size limits?**  
A: Yes: a soft limit of **16,000 characters** for text pages and **200 items** for checklists to keep memory usage and UI responsiveness optimal.

---

## Development & Offline Unit Tests

The repository includes an offline WoW 1.60.1 API mock (with Secret Value proxy simulation) and an automated unit test suite:

```bash
lua tests/run_tests.lua
```
