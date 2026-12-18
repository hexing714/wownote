local _, ns = ...
if type(ns) ~= "table" then
    ns = _G and _G.WowNote or {}
end

local Sidebar = {}

-- Create the left sidebar panel containing the New Page button, search box, and pooled page list.
function Sidebar:Create(parent)
    local Theme = ns.Theme
    local L = ns.L or {}

    local panel = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    panel:SetWidth(205)
    Theme.ApplyBackdrop(panel, Theme.Colors.bgSidebar, Theme.Colors.border)

    -- + New Page Button
    local newBtn = Theme.CreateFlatButton(panel, L.NEW_PAGE or "+ New Page", 189, 26, {
        bg = Theme.Colors.bgButtonAct,
    })
    newBtn:SetPoint("TOPLEFT", 8, -8)
    newBtn:SetScript("OnClick", function()
        ns.SafeCall("Sidebar:NewPage", function()
            local p = ns.NoteManager:CreatePage({})
            ns.NoteManager:SetActivePage(p.id)
        end)
    end)

    -- Global Search Box (200ms debounced)
    local searchBox = Theme.CreateFlatEditBox(panel, 189, 24, L.SEARCH_PLACEHOLDER or "Search...")
    searchBox:SetPoint("TOPLEFT", newBtn, "BOTTOMLEFT", 0, -6)
    panel.searchBox = searchBox

    local debouncedRefresh = ns.Debounce(0.20, function()
        panel:Refresh()
    end)
    searchBox:SetScript("OnTextChanged", function()
        debouncedRefresh()
    end)

    -- Scrollable Page List
    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 6, -70)
    scroll:SetPoint("BOTTOMRIGHT", -24, 8)
    panel.scroll = scroll

    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(172, 200)
    scroll:SetScrollChild(content)
    panel.content = content

    -- Pooled Page Row Buttons
    panel._pool = ns.CreateFramePool(function()
        local btn = CreateFrame("Button", nil, content, "BackdropTemplate")
        btn:SetSize(172, 34)
        btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        Theme.ApplyBackdrop(btn, Theme.Colors.bgItem, Theme.Colors.border)

        local icon = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        icon:SetPoint("LEFT", 6, 0)
        icon:SetWidth(20)
        btn.iconText = icon

        local badge = btn:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        badge:SetPoint("RIGHT", -6, 0)
        badge:SetJustifyH("RIGHT")
        btn.badgeText = badge

        local title = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        title:SetPoint("LEFT", icon, "RIGHT", 2, 0)
        title:SetPoint("RIGHT", badge, "LEFT", -4, 0)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        btn.titleText = title

        btn:SetScript("OnEnter", function(selfBtn)
            if not selfBtn._isActive then
                Theme.ApplyBackdrop(selfBtn, Theme.Colors.bgItemHover, Theme.Colors.border)
            end
        end)
        btn:SetScript("OnLeave", function(selfBtn)
            if not selfBtn._isActive then
                Theme.ApplyBackdrop(selfBtn, Theme.Colors.bgItem, Theme.Colors.border)
            end
        end)
        btn:SetScript("OnClick", function(selfBtn, mouseButton)
            local p = selfBtn._page
            if not p then
                return
            end
            if mouseButton == "RightButton" then
                panel:OpenPageContextMenu(selfBtn, p)
            else
                ns.Dialogs:HideContextMenu()
                ns.NoteManager:SetActivePage(p.id)
            end
        end)
        return btn
    end, function(btn)
        btn._page = nil
        btn._pageId = nil
        btn._isActive = false
    end)

    -- Display the right-click context menu for a sidebar page entry.
    function panel:OpenPageContextMenu(anchor, page)
        local isChar = (page.scope == "char")
        ns.Dialogs:ShowContextMenu(anchor, {
            {
                text = L.MENU_RENAME or "Rename",
                onClick = function()
                    ns.Dialogs:ShowRenameDialog(page.title, function(newTitle)
                        ns.NoteManager:RenamePage(page.id, newTitle)
                    end)
                end,
            },
            {
                text = page.pinned and (L.MENU_UNPIN or "Unpin") or (L.MENU_PIN or "Pin"),
                onClick = function()
                    ns.NoteManager:TogglePin(page.id)
                end,
            },
            {
                text = L.MENU_DUPLICATE or "Duplicate",
                onClick = function()
                    local copy = ns.NoteManager:DuplicatePage(page.id)
                    if copy then
                        ns.NoteManager:SetActivePage(copy.id)
                    end
                end,
            },
            {
                text = L.MENU_MOVE_UP or "Move Up",
                onClick = function()
                    ns.NoteManager:MovePage(page.id, "up")
                end,
            },
            {
                text = L.MENU_MOVE_DOWN or "Move Down",
                onClick = function()
                    ns.NoteManager:MovePage(page.id, "down")
                end,
            },
            {
                text = isChar and (L.MENU_SCOPE_ACCOUNT or "Account Shared") or (L.MENU_SCOPE_CHAR or "Character Only"),
                onClick = function()
                    ns.NoteManager:SetPageScope(page.id, isChar and "account" or "char")
                end,
            },
            {
                text = L.MENU_DELETE or "Delete",
                danger = true,
                onClick = function()
                    ns.Dialogs:ShowConfirmDelete(page.title, function()
                        ns.NoteManager:DeletePage(page.id)
                    end)
                end,
            },
        })
    end

    -- Rebuild the visible sidebar page list using the current search query and pooled buttons.
    function panel:Refresh()
        if not ns.NoteManager then
            return
        end
        self._pool:ReleaseAll()

        local query = self.searchBox:GetText() or ""
        local pages = ns.NoteManager:SearchPages(query)
        local activeId = ns.NoteManager:GetActivePageId()

        local y = -2
        for i = 1, #pages do
            local page = pages[i]
            local btn = self._pool:Acquire()
            btn._page = page
            btn._pageId = page.id
            btn._isActive = (page.id == activeId)
            btn:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, y)

            if btn._isActive then
                Theme.ApplyBackdrop(btn, Theme.Colors.bgItemActive, Theme.Colors.borderAccent)
            else
                Theme.ApplyBackdrop(btn, Theme.Colors.bgItem, Theme.Colors.border)
            end

            -- Mode & Pin icon
            local modeTag = (page.mode == "checklist") and "|cff81c784[V]|r" or "|cff90caf9[T]|r"
            btn.iconText:SetText(modeTag)

            local pinPrefix = page.pinned and "|cffffd54f*|r " or ""
            local scopePrefix = (page.scope == "char") and "|cffce93d8[C]|r " or ""
            btn.titleText:SetText(pinPrefix .. scopePrefix .. (page.title or ""))

            if page.mode == "checklist" then
                local done, total = ns.NoteManager:GetChecklistProgress(page)
                btn.badgeText:SetText(string.format("%d/%d", done, total))
            else
                btn.badgeText:SetText("")
            end

            y = y - 38
        end

        self.content:SetHeight(math.max(40, math.abs(y) + 6))
    end

    return panel
end

ns.Sidebar = Sidebar
return Sidebar
