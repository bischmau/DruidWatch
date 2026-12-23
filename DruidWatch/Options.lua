local _, Watch = ...
if not Watch.enabled then return end

local function label(parent, caption, font, x, y, width)
    local text = parent:CreateFontString(nil, "OVERLAY", font)
    text:SetPoint("TOPLEFT", x, y)
    text:SetWidth(width)
    text:SetJustifyH("LEFT")
    text:SetText(caption)
    return text
end

local function button(parent, caption, width, x, y, action)
    local control = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    control:SetSize(width, 24)
    control:SetPoint("TOPLEFT", x, y)
    control:SetText(caption)
    control:SetScript("OnClick", action)
    return control
end

local function divider(parent, y)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetSize(420, 1)
    line:SetPoint("TOPLEFT", 19, y)
    line:SetColorTexture(0.52, 0.46, 0.34, 0.35)
end

local function createPage(title, footer, iconTexture)
    local canvas = CreateFrame("Frame")
    local scroll = CreateFrame("ScrollFrame", nil, canvas, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT", -26, footer and 46 or 0)
    local page = CreateFrame("Frame", nil, scroll)
    page:SetWidth(465)
    scroll:SetScrollChild(page)
    local heading = label(page, title, "GameFontNormalLarge", 19, -20, 420)
    if iconTexture then
        local icon = page:CreateTexture(nil, "ARTWORK")
        icon:SetSize(28, 28)
        icon:SetPoint("TOPLEFT", 19, -15)
        icon:SetTexture(iconTexture)
        heading:ClearAllPoints()
        heading:SetPoint("LEFT", icon, "RIGHT", 9, 0)
        heading:SetWidth(383)
    end
    return canvas, page, scroll
end

local function setting(key, text, action, hint)
    return {key = key, label = text, apply = action, hint = hint}
end

local function attachTooltip(control, title, hint)
    local function hideTooltip(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end

    control:HookScript("OnEnter", function(self)
        if self.IsMenuOpen and self:IsMenuOpen() then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(title)
        GameTooltip:AddLine(hint, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    control:HookScript("OnLeave", hideTooltip)
    if control.IsMenuOpen then
        control:HookScript("OnMouseDown", hideTooltip)
        if control.OnMenuOpened then hooksecurefunc(control, "OnMenuOpened", hideTooltip) end
    end
end


local function createSettingRow(page, row, y)
    local db = Watch.db
    local key = row.key
    local apply = row.apply or Watch.Apply
    local sync
    local caption = label(page, row.label, "GameFontHighlight", 19, y - 5, 270)
    local control
    if row.choices then
        control = CreateFrame("DropdownButton", nil, page, "WowStyle1DropdownTemplate")
        control:SetSize(144, 24)
        control:SetPoint("TOPLEFT", 300, y)
        control:SetupMenu(function(_, menu)
            for _, choice in ipairs(row.choices()) do
                local value, caption = choice[1], choice[2]
                menu:CreateRadio(caption, function() return db[key] == value end, function()
                    db[key] = value
                    apply()
                end)
            end
        end)
        sync = function() control:GenerateMenu() end
    else
        control = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
        control:SetSize(25, 25)
        control:SetPoint("TOPLEFT", 302, y)
        control:SetScript("OnClick", function(self)
            db[key] = self:GetChecked() and true or false
            apply()
        end)
        sync = function() control:SetChecked(db[key]) end
    end
    if row.hint then
        attachTooltip(control, row.label, row.hint)
    end
    return sync, caption
end

local function createSettingsPage(definition)
    local canvas, page = createPage(definition.title, true)
    local y = -58
    local controlX = 300
    local updates, keys = {}, {}
    if definition.note then
        local note = label(page, definition.note, "GameFontHighlightSmall", 19, y, 420)
        y = y - note:GetStringHeight() - 13
        divider(page, y)
        y = y - 16
    end

    for index, row in ipairs(definition) do
        if row.heading then
            if index > 1 then y = y - 16 end
            label(page, row.heading, "GameFontNormal", 19, y, 420)
            y = y - 26
        elseif row.actions then
            y = y - 12
            local gap = 8
            local width = 102
            local startX = 464 - #row.actions * width - (#row.actions - 1) * gap
            for column, action in ipairs(row.actions) do
                local control = button(page, action.label, width, startX + (column - 1) * (width + gap), y, action.action)
                if action.hint then attachTooltip(control, action.label, action.hint) end
            end
            y = y - 32
        elseif row.action then
            local width = row.width or 144
            button(page, row.label, width, row.width and 464 - width or controlX, y, row.action)
            y = y - 32
        else
            local sync, caption = createSettingRow(page, row, y)
            keys[#keys + 1] = row.key
            updates[#updates + 1] = sync
            y = y - math.max(32, math.ceil(caption:GetStringHeight()) + 15)
        end
    end

    local function refresh()
        for _, update in ipairs(updates) do update() end
    end

    local restore = button(canvas, "Restore", 105, 0, 0, function()
        Watch.RestoreOptions(keys)
        definition.restore()
        refresh()
    end)
    restore:ClearAllPoints()
    restore:SetPoint("BOTTOMLEFT", canvas, "BOTTOMLEFT", 19, 12)
    canvas:SetScript("OnShow", refresh)
    page:SetHeight(-y + 22)
    refresh()
    return canvas
end

local function attachSettingsSearch(canvas, helpScroll, footer, pages)
    local search = CreateFrame("EditBox", nil, canvas, "SearchBoxTemplate")
    search:SetPoint("TOPLEFT", 225, -16)
    search:SetSize(214, 24)
    search:SetAutoFocus(false)
    search:SetMaxLetters(80)

    local scroll = CreateFrame("ScrollFrame", nil, canvas, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -49)
    scroll:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT", -26, 8)
    local panel = CreateFrame("Frame", nil, scroll)
    panel:SetWidth(465)
    scroll:SetScrollChild(panel)

    local status = label(panel, "No matching settings.", "GameFontHighlight", 19, -4, 420)
    local results = {}
    for _, page in ipairs(pages) do
        local heading
        for _, spec in ipairs(page) do
            if spec.heading then
                heading = spec.heading
            elseif spec.key or spec.action then
                local row = CreateFrame("Frame", nil, panel)
                row:SetWidth(465)
                local path = heading and (page.title .. " / " .. heading) or page.title
                label(row, path, "GameFontNormalSmall", 19, -2, 420)
                local sync, caption
                if spec.action then
                    button(row, spec.label, 144, 19, -18, spec.action)
                else
                    sync, caption = createSettingRow(row, spec, -18)
                end
                row:SetHeight(caption and math.max(49, 33 + math.ceil(caption:GetStringHeight())) or 49)
                results[#results + 1] = {
                    row = row, sync = sync, choices = spec.choices,
                    keywords = (path .. " " .. spec.label):lower(),
                }
            end
        end
    end

    local function refresh()
        local query = strtrim(search:GetText():lower())
        local height = 0
        for _, result in ipairs(results) do
            local matches = query ~= ""
            for word in query:gmatch("%S+") do
                if not result.searchText:find(word, 1, true) then
                    matches = false
                    break
                end
            end
            if matches then
                result.row:ClearAllPoints()
                result.row:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -height)
                if result.sync then result.sync() end
                height = height + result.row:GetHeight()
            end
            result.row:SetShown(matches)
        end
        helpScroll:SetShown(query == "")
        scroll:SetShown(query ~= "")
        status:SetShown(query ~= "" and height == 0)
        panel:SetHeight(math.max(height + 8, 30))
        scroll:SetVerticalScroll(0)
    end

    local function refreshIndex()
        for _, result in ipairs(results) do
            local keywords = result.keywords
            if result.choices then
                for _, choice in ipairs(result.choices()) do
                    keywords = keywords .. " " .. choice[2]:lower()
                end
            end
            result.searchText = keywords
        end
        refresh()
    end
    search:HookScript("OnTextChanged", refresh)
    canvas:HookScript("OnShow", refreshIndex)
    refreshIndex()
end

function Watch.CreateOptions()
    local db = Watch.db
    local forms = {title = "Forms", restore = Watch.Apply,
        note = "Choose a form for each area. Bear includes Dire Bear. Unlearned forms are skipped.",
        {heading = "Form by content"}}
    local function formRow(key, title, first)
        return {key = key, label = title, choices = function()
            local choices = {{0, first}, {5487, "Bear"}, {768, "Cat"}, {24858, "Moonkin"},
                {783, "Travel"}, {1066, "Aquatic"}}
            if key == "combatForm" then table.insert(choices, 2, {-1, "No reminder"}) end
            return choices
        end}
    end
    for _, context in ipairs(Watch.contexts) do
        local row = formRow(context[1], context[2], "No reminder")
        if context[1] == "capital" then
            row.hint = "Cat Form reminders pause indoors and for four seconds after going outside or dismounting."
        end
        forms[#forms + 1] = row
    end
    forms[#forms + 1] = formRow("combatForm", "Combat form", "Use area setting")
    forms[#forms + 1] = setting("combatOnly", "Form reminders in combat only")
    forms[#forms + 1] = {heading = "Situational forms"}
    forms[#forms + 1] = setting("aquaticWhileSwimming", "Aquatic Form while swimming", nil,
        "Overrides the area form while swimming out of combat and unmounted.")
    forms[#forms + 1] = {label = "Test alert", action = function() Watch.Test(768) end}
    local alerts = {title = "Warnings", restore = Watch.Apply,
        setting("hideMounted", "Ignore while mounted"),
        setting("sound", "Play a warning sound"),
        {heading = "Icon"}}
    alerts[#alerts + 1] = {key = "iconSize", label = "Icon size", apply = Watch.SetIconSize,
        hint = "Changes the reminder icon and its animated highlight.",
        choices = function()
            local choices = {}
            for _, size in ipairs(Watch.iconSizes) do
                choices[#choices + 1] = {size, ("%d px"):format(size)}
            end
            return choices
        end}
    alerts[#alerts + 1] = {actions = {
        {label = "Move", action = function(self)
            self:SetText(Watch.ToggleMove() and "Lock" or "Move")
        end},
        {label = "Reset", action = Watch.ResetPosition, hint = "Resets the reminder icon position."},
    }}
    alerts[#alerts + 1] = {label = "Test alert", width = 212, action = function() Watch.Test(1126) end}
    local pages = {
        forms,
        {title = "Buffs", restore = Watch.Apply,
            note = "Checks your own buffs from any caster. Gift of the Wild also counts as Mark.",
            setting("mark", "Mark of the Wild"),
            setting("thorns", "Thorns"),
            {label = "Test alert", action = function() Watch.Test(467) end}},
        alerts,
    }

    local overview, page, overviewScroll = createPage("DruidWatch", false, Watch.icon)
    label(page, "Druid form and buff reminders for WoW. Configure each area and customize the warning icon.", "GameFontHighlight", 19, -58, 420)
    divider(page, -101)
    label(page, "Chat commands", "GameFontNormal", 19, -119, 420)
    local commandY = -137
    local commands = {
        "/dw — open options",
        "/dw status — show the current status in chat",
        "/dw forms — check your form",
        "/dw buffs — check your buffs",
        "/dw test — preview the reminder",
    }
    for _, command in ipairs(commands) do
        label(page, "•", "GameFontHighlightSmall", 21, commandY, 12)
        local line = label(page, command, "GameFontHighlight", 35, commandY, 404)
        commandY = commandY - line:GetStringHeight() - 4
    end
    page:SetHeight(-commandY + 10)

    local footer = CreateFrame("Frame", nil, overview)
    footer:SetPoint("BOTTOMLEFT")
    footer:SetPoint("BOTTOMRIGHT")
    local disclaimer = label(footer,
        "DruidWatch was developed with AI assistance from OpenAI Codex. Alerts are offered without a guarantee of accuracy.",
        "GameFontHighlightSmall", 19, 0, 420)
    disclaimer:ClearAllPoints()
    disclaimer:SetPoint("BOTTOMLEFT", footer, "BOTTOMLEFT", 19, 12)
    disclaimer:SetTextColor(0.73, 0.73, 0.73)
    local disclaimerTitle = label(footer, "Disclaimer", "GameFontNormal", 19, 0, 420)
    disclaimerTitle:ClearAllPoints()
    disclaimerTitle:SetPoint("BOTTOMLEFT", disclaimer, "TOPLEFT", 0, 6)
    footer:SetHeight(28 + disclaimer:GetStringHeight() + disclaimerTitle:GetStringHeight())
    divider(footer, 0)
    overviewScroll:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT", -26, 8)

    local category = Settings.RegisterCanvasLayoutCategory(overview, "DruidWatch")
    Settings.RegisterAddOnCategory(category)
    for _, definition in ipairs(pages) do
        local child = Settings.RegisterCanvasLayoutSubcategory(category, createSettingsPage(definition), definition.title)
        Settings.RegisterAddOnCategory(child)
    end
    attachSettingsSearch(overview, overviewScroll, footer, pages)

    SLASH_DruidWatch1 = "/dw"
    SlashCmdList.DruidWatch = function(message)
        local command, kind = message:lower():match("^%s*(%S+)%s*(.-)%s*$")
        if command == "status" then
            if not Watch.Check(kind) then
                DEFAULT_CHAT_FRAME:AddMessage("DW - Usage: /dw [status|forms|buffs|test]", 1, 1, 1)
            end
            return
        end
        if command and kind == "" and Watch.Check(command) then return end
        Settings.OpenToCategory(category:GetID())
    end
end
