local _, ns = ...
local L = ns.L

local PANEL_WIDTH = 256
local PANEL_OFFSET = -3 -- the window borders touch
local MARGIN = 14
local CHECK_SIZE = 22
local SEARCH_ROW = 28 -- Blizzard's search box, between the title and the pages
local LIST_BOTTOM = -380 + SEARCH_ROW -- from the top of the main page
local MIN_ROW_HEIGHT, MAX_ROW_HEIGHT = 19, 22
local SCROLL_BAR_ROOM = 16
local DISCORD_URL = "https://discord.gg/2gfEKGAT46"

local panel, main, options, optionsButton, resetButton
local roleChecks, dungeonChecks = {}, {}
local difficultyHeader, difficultyDropdown, listHeader, list, content
local hideRoleCheck, hideClassCheck
local optionChecks, dropdowns = {}, {}
local showingOptions = false

local function ShowTooltip(owner, title, text)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(title, 1, 1, 1)
	if text then
		GameTooltip:AddLine(text, nil, nil, nil, true)
	end
	GameTooltip:Show()
end

local function CreateCheck(parent, onClick)
	local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	check:SetSize(CHECK_SIZE, CHECK_SIZE)
	check:SetMotionScriptsWhileDisabled(true)
	check:SetScript("OnClick", function(self)
		local checked = self:GetChecked()
		PlaySound(checked and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
		onClick(self, checked)
		ns.RefreshPanel()
	end)
	check:SetScript("OnEnter", function(self)
		ShowTooltip(self, self.tooltipTitle, self.tooltipText)
	end)
	check:SetScript("OnLeave", GameTooltip_Hide)
	ns.SkinCheck(check)
	return check
end

-- A check box with its label on the right.
local function CreateLabelledCheck(parent, label, tooltip, y, onClick)
	local check = CreateCheck(parent, onClick)
	check:SetPoint("TOPLEFT", MARGIN, y)
	check.Text:SetFontObject("GameFontHighlightSmall")
	check.Text:SetText(label)
	check.tooltipTitle = label
	check.tooltipText = tooltip
	ns.SkinText(check.Text)
	return check
end

local function CreateHeader(parent, text, y)
	local header = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	header:SetPoint("TOPLEFT", MARGIN, y)
	header:SetText(text)
	ns.SkinHeader(header)
	return header
end

local function CreateButton(parent, text, width, onClick)
	local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	button:SetSize(width, 22)
	button:SetText(text)
	button:SetScript("OnClick", onClick)
	ns.SkinButton(button)
	return button
end

local function CreateRoles()
	CreateHeader(main, L.ROLES, -28)
	for index, role in ipairs(ns.ROLES) do
		local check = CreateCheck(main, function(_, checked) ns.SetRole(role.key, checked) end)
		check:SetPoint("TOPLEFT", MARGIN + (index - 1) * 76, -46)
		check.tooltipTitle = role.name
		check.icon = main:CreateTexture(nil, "ARTWORK")
		check.icon:SetSize(30, 30)
		check.icon:SetPoint("LEFT", check, "RIGHT", 2, 0)
		check.icon:SetAtlas(role.atlas)
		roleChecks[role.key] = check
	end
end

-- A drop-down where several difficulties can be ticked.
local function CreateDifficulties()
	difficultyHeader = CreateHeader(main, L.DIFFICULTY, -82)
	local function IsSelected(key)
		if ns.GetPage() == "DUNGEONS" then
			return ns.GetSelectedDifficulties()[key] or false
		end
		return ns.GetPageDifficulties()[key] or false
	end
	local function Toggle(key)
		local set = ns.GetPage() == "DUNGEONS" and ns.SetDifficulty or ns.SetPageDifficulty
		set(key, not IsSelected(key))
	end
	difficultyDropdown = CreateFrame("DropdownButton", nil, main, "WowStyle1DropdownTemplate")
	difficultyDropdown:SetPoint("TOPLEFT", MARGIN, -99)
	difficultyDropdown:SetWidth(PANEL_WIDTH - 2 * MARGIN)
	difficultyDropdown:SetDefaultText(L.ALL_DIFFICULTIES)
	difficultyDropdown:SetupMenu(function(_, rootDescription)
		for _, difficulty in ipairs(ns.GetPage() == "DUNGEONS" and ns.DIFFICULTIES or ns.RAID_DIFFICULTIES) do
			rootDescription:CreateCheckbox(difficulty.name, IsSelected, Toggle, difficulty.key)
		end
	end)
	ns.SkinDropdown(difficultyDropdown)
end

local function CreateHideChecks()
	hideRoleCheck = CreateLabelledCheck(main, L.HIDE_FULL_ROLE, L.HIDE_FULL_ROLE_TIP, -130,
		function(_, checked) ns.SetFullRoleHidden(checked) end)
	hideClassCheck = CreateLabelledCheck(main, L.HIDE_CLASS, L.HIDE_CLASS_TIP, -150,
		function(_, checked) ns.SetClassHidden(checked) end)
end

local function CreateList()
	listHeader = CreateHeader(main, L.DUNGEONS, -178)
	list = CreateFrame("ScrollFrame", nil, main, "ScrollFrameTemplate")
	if list.ScrollBar then
		list.ScrollBar:SetHideIfUnscrollable(true)
	end
	content = CreateFrame("Frame", nil, list)
	list:SetScrollChild(content)
end

local function GetDungeonCheck(index)
	local check = dungeonChecks[index]
	if not check then
		check = CreateCheck(content, function(self, checked)
			local set = ns.GetPage() == "DUNGEONS" and ns.SetDungeon or ns.SetEntry
			set(self.groupID, checked)
		end)
		check.Text:SetFontObject("GameFontHighlight")
		check.name = check:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		check.name:SetJustifyH("LEFT")
		check.name:SetWordWrap(false)
		ns.SkinText(check.Text)
		ns.SkinText(check.name)
		dungeonChecks[index] = check
	end
	return check
end

local function RefreshList(pageName, page, top)
	local dungeonPage = pageName == "DUNGEONS"
	local entries = dungeonPage and ns.GetSeasonDungeons() or ns.GetEntries()
	local selected = dungeonPage and ns.GetSelectedDungeons() or ns.GetSelectedEntries()
	local abbreviations = dungeonPage or page.abbreviations

	-- Quests and custom groups may offer a single activity: nothing to choose then.
	local empty = #entries == 0 or (#entries == 1 and not dungeonPage and not page.difficulty)
	listHeader:SetShown(not empty)
	list:SetShown(not empty)
	listHeader:ClearAllPoints()
	listHeader:SetPoint("TOPLEFT", MARGIN, top + 18)

	local height = top - LIST_BOTTOM
	local rowHeight = math.max(MIN_ROW_HEIGHT, math.min(MAX_ROW_HEIGHT, height / math.max(#entries, 1)))
	local scrolls = #entries * rowHeight > height + 0.5
	local width = PANEL_WIDTH - MARGIN - 8 - (scrolls and SCROLL_BAR_ROOM or 0)
	list:ClearAllPoints()
	list:SetPoint("TOPLEFT", MARGIN, top)
	list:SetSize(width, height)
	content:SetSize(width, math.max(#entries * rowHeight, 1))
	if list.page ~= pageName then
		list.page = pageName
		list:SetVerticalScroll(0)
	end

	for index, entry in ipairs(entries) do
		local check = GetDungeonCheck(index)
		check.groupID = entry.groupID
		check.tooltipTitle = entry.name
		check.tooltipText = dungeonPage and L.DUNGEONS_HINT or L.ENTRIES_HINT
		check.Text:SetText(abbreviations and entry.abbreviation or "")
		check.name:ClearAllPoints()
		check.name:SetPoint("LEFT", check, "RIGHT", abbreviations and 52 or 2, 0)
		check.name:SetPoint("RIGHT", content, "RIGHT", -2, 0)
		check.name:SetText(entry.name)
		check:SetChecked(selected[entry.groupID] or false)
		check:ClearAllPoints()
		check:SetPoint("TOPLEFT", 0, -(index - 1) * rowHeight)
		check:Show()
		selected[entry.groupID] = nil
	end
	for index = #entries + 1, #dungeonChecks do
		dungeonChecks[index]:Hide()
	end

	-- Whatever is left was checked in Blizzard's own menu and still filters the search.
	local others = 0
	for _ in pairs(selected) do
		others = others + 1
	end
	if empty then
		main.note:SetText(dungeonPage and L.NO_DUNGEONS or L.NOTHING_TO_FILTER)
	else
		main.note:SetText(others > 0 and L.OTHER_DUNGEONS:format(others) or "")
	end
end

-- The options take the place of the filters inside the same window.
local function CreateOptions()
	local y = -30
	local function Header(text)
		CreateHeader(options, text, y)
		y = y - 18
	end
	local function Option(label, tooltip, isChecked, onClick)
		local check = CreateLabelledCheck(options, label, tooltip, y, onClick)
		check.isChecked = isChecked
		optionChecks[#optionChecks + 1] = check
		y = y - 24
	end
	local function Toggle(key, label, tooltip)
		Option(label, tooltip, function() return ns.db[key] end, function(_, checked)
			ns.db[key] = checked and true or false
		end)
	end
	-- choices() is read each time the menu opens, so it follows the addons in use.
	local function Dropdown(key, choices, apply)
		local dropdown = CreateFrame("DropdownButton", nil, options, "WowStyle1DropdownTemplate")
		dropdown:SetPoint("TOPLEFT", MARGIN, y - 2)
		dropdown:SetWidth(PANEL_WIDTH - 2 * MARGIN)
		local function IsSelected(value)
			return ns.db[key] == value
		end
		local function SetSelected(value)
			ns.db[key] = value
			apply()
		end
		dropdown:SetupMenu(function(_, rootDescription)
			for _, choice in ipairs(choices()) do
				rootDescription:CreateRadio(choice.name, IsSelected, SetSelected, choice.value)
			end
		end)
		ns.SkinDropdown(dropdown)
		dropdowns[#dropdowns + 1] = dropdown
		y = y - 34
	end

	Header(L.OPT_THEME)
	Dropdown("theme", ns.GetThemes, ns.ApplyTheme)
	Header(L.OPT_LANGUAGE)
	Dropdown("language", function()
		return { { value = "CLIENT", name = L.LANGUAGE_CLIENT }, { value = "ENGLISH", name = L.LANGUAGE_ENGLISH } }
	end, function() end)
	Header(L.OPTIONS)
	Toggle("autoRoleCheck", L.OPT_ROLE_CHECK, L.OPT_ROLE_CHECK_TIP)
	Toggle("oneClickSignUp", L.OPT_ONE_CLICK, L.OPT_ONE_CLICK_TIP)
	Toggle("autoSearch", L.OPT_AUTO_SEARCH, L.OPT_AUTO_SEARCH_TIP)

	y = y - 4
	Header(L.OPT_OPACITY)
	local slider = CreateFrame("Frame", nil, options, "MinimalSliderWithSteppersTemplate")
	slider:SetPoint("TOPLEFT", MARGIN, y)
	slider:SetWidth(PANEL_WIDTH - 2 * MARGIN - 40) -- room for the percentage
	slider:Init(ns.db.opacity, 20, 100, 16, {
		[MinimalSliderWithSteppersMixin.Label.Right] = function(value)
			return math.floor(value + 0.5) .. " %"
		end,
	})
	slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
		ns.db.opacity = math.floor(value + 0.5)
		ns.ApplyTheme()
	end, slider)

	-- An addon cannot open a web page: the button shows the link, ready to copy.
	local link
	local discord = CreateButton(options, "Discord", PANEL_WIDTH - 2 * MARGIN, function()
		link:SetShown(not link:IsShown())
		if link:IsShown() then
			link:SetText(DISCORD_URL)
			link:SetFocus()
			link:HighlightText()
		end
	end)
	discord:SetPoint("TOPLEFT", MARGIN, y - 34)
	link = CreateFrame("EditBox", nil, options, "InputBoxTemplate")
	link:SetSize(PANEL_WIDTH - 2 * MARGIN - 8, 20)
	link:SetPoint("TOPLEFT", MARGIN + 6, y - 60)
	link:SetAutoFocus(false)
	link:Hide()
	link:SetScript("OnEscapePressed", link.ClearFocus)
	-- Typing over the link puts it back.
	link:SetScript("OnTextChanged", function(self, byUser)
		if byUser then
			self:SetText(DISCORD_URL)
			self:HighlightText()
		end
	end)
	local hint = link:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	hint:SetPoint("TOPLEFT", link, "BOTTOMLEFT", -6, -4)
	hint:SetText(L.COPY_LINK)
	ns.SkinText(hint)

	for _, check in ipairs(optionChecks) do
		check.Text:SetWidth(PANEL_WIDTH - 2 * MARGIN - CHECK_SIZE)
		check.Text:SetJustifyH("LEFT")
	end
end

function ns.RefreshPanel()
	if not panel or not panel:IsVisible() then return end

	main:SetShown(not showingOptions)
	options:SetShown(showingOptions)
	resetButton:SetShown(not showingOptions)
	optionsButton:SetText(showingOptions and L.BACK or L.OPTIONS)

	if showingOptions then
		for _, check in ipairs(optionChecks) do
			check:SetChecked(check.isChecked())
		end
		for _, dropdown in ipairs(dropdowns) do
			dropdown:GenerateMenu()
		end
		return
	end

	local roles, available = ns.GetRoles()
	for key, check in pairs(roleChecks) do
		check:SetChecked(roles[key])
		check:SetEnabled(available[key])
		check.icon:SetDesaturated(not available[key])
		check.icon:SetAlpha(available[key] and 1 or 0.4)
		check.tooltipText = not available[key] and L.ROLE_UNAVAILABLE or nil
	end

	local pageName = ns.GetPage()
	local page = ns.PAGES[pageName]
	if not page then return end

	-- The blocks under the roles move up when the page has no use for one of them.
	local y = -82
	difficultyHeader:SetShown(page.difficulty or false)
	difficultyDropdown:SetShown(page.difficulty or false)
	if page.difficulty then
		-- An open menu keeps itself up to date.
		if not difficultyDropdown:IsMenuOpen() then
			difficultyDropdown:GenerateMenu()
		end
		y = -130
	end
	for _, check in ipairs({ hideRoleCheck, hideClassCheck }) do
		check:SetShown(page.hideChecks or false)
		if page.hideChecks then
			check:ClearAllPoints()
			check:SetPoint("TOPLEFT", MARGIN, y)
			y = y - 20
		end
	end
	hideRoleCheck:SetChecked(ns.db.hideFullRole)
	hideClassCheck:SetChecked(ns.IsClassHidden())

	listHeader:SetText(page.header)
	RefreshList(pageName, page, y - (page.hideChecks and 26 or 22))
end

function ns.OpenOptions()
	showingOptions = true
	if not panel:IsVisible() then
		ns.Print(L.OPEN_FINDER)
	end
	ns.RefreshPanel()
end

-- Raider.IO puts its profile window where the panel goes, so it is moved to the
-- right of the panel. A position chosen by the user (relative to the screen) is kept.
local raiderPoint, raiderHooked, movingRaider

local function PlaceRaiderIO()
	local anchor = RaiderIO_ProfileTooltipAnchor
	if not anchor or movingRaider then return end
	local point, relativeTo, relativePoint, x, y = anchor:GetPoint()
	local target
	if panel:IsVisible() then
		if relativeTo and (relativeTo == PVEFrame or relativeTo == PGFDialog) then
			raiderPoint = { point, relativeTo, relativePoint, x, y }
			target = { point, panel, relativePoint, x, y }
		end
	elseif relativeTo == panel then
		target = raiderPoint
	end
	if not target then return end

	movingRaider = true
	anchor:ClearAllPoints()
	anchor:SetPoint(unpack(target))
	movingRaider = false
end

local function HookRaiderIO()
	local anchor = RaiderIO_ProfileTooltipAnchor
	if raiderHooked or not anchor then return end
	raiderHooked = true
	hooksecurefunc(anchor, "SetPoint", PlaceRaiderIO)
end

-- Blizzard's own search box and refresh button are borrowed while the panel is
-- shown: the game blocks a search started from an addon's copy. They are only
-- re-anchored, never re-parented, as their scripts take the parent for the search panel.
local searchHome -- where they were, while they are in the panel

local function PlaceSearch(inPanel)
	if inPanel == (searchHome ~= nil) then return end
	local searchPanel = LFGListFrame.SearchPanel
	local box, refresh = searchPanel.SearchBox, searchPanel.RefreshButton
	local autoComplete = searchPanel.AutoCompleteFrame

	if not inPanel then
		for frame, home in pairs(searchHome) do
			if home.points then
				frame:ClearAllPoints()
				for _, point in ipairs(home.points) do
					frame:SetPoint(unpack(point, 1, 5))
				end
			end
			frame:SetFrameLevel(home.level)
		end
		searchHome = nil
		return
	end

	-- Read now rather than hard-coded: interface addons move these widgets.
	searchHome = { [autoComplete] = { level = autoComplete:GetFrameLevel() } } -- it follows the box
	for _, frame in ipairs({ box, refresh }) do
		local points = {}
		for index = 1, frame:GetNumPoints() do
			points[index] = { frame:GetPoint(index) }
		end
		searchHome[frame] = { points = points, level = frame:GetFrameLevel() }
	end

	-- Both sides are anchored, so that the width Blizzard sets on show has no effect.
	local y = -28 - SEARCH_ROW / 2
	box:ClearAllPoints()
	box:SetPoint("LEFT", panel, "TOPLEFT", MARGIN + 4, y) -- its border sticks out on the left
	box:SetPoint("RIGHT", panel, "TOPRIGHT", -40, y) -- room for the refresh button
	refresh:ClearAllPoints()
	refresh:SetPoint("LEFT", box, "RIGHT", 0, 0)

	-- The panel would draw over them; the suggestions go over everything.
	box:SetFrameLevel(panel:GetFrameLevel() + 30)
	refresh:SetFrameLevel(panel:GetFrameLevel() + 30)
	autoComplete:SetFrameLevel(panel:GetFrameLevel() + 40)
end

local function UpdateVisibility()
	local searchPanel = LFGListFrame.SearchPanel
	panel:SetShown(ns.GetPage() ~= nil)
	PlaceSearch(panel:IsShown())
	HookRaiderIO()
	PlaceRaiderIO()
	if not panel:IsVisible() then return end

	-- The panel continues Blizzard's window, or Premade Groups Filter's when it is open.
	local anchor = PVEFrame
	if PGFDialog and PGFDialog:IsVisible() then
		anchor = PGFDialog
	end
	panel:ClearAllPoints()
	panel:SetPoint("TOPLEFT", anchor, "TOPRIGHT", PANEL_OFFSET, 0)
	ns.RefreshPanel()
end

-- Wait one frame so that Blizzard and other addons have placed their own windows.
local function QueueUpdate()
	C_Timer.After(0, UpdateVisibility)
end

-- Blizzard opens a group's tooltip right of the list, on top of the panel. It goes
-- right of the panel instead; Raider.IO's window follows the tooltip by itself.
local function PlaceGroupTooltip(tooltip)
	if tooltip ~= GameTooltip or not panel:IsVisible() then return end
	tooltip:SetAnchorType("ANCHOR_NONE")
	tooltip:ClearAllPoints()
	tooltip:SetPoint("TOPLEFT", panel, "TOPRIGHT", 0, 0)
end

function ns.InitPanel()
	local searchPanel = LFGListFrame.SearchPanel
	panel = CreateFrame("Frame", "PremadeViewerLogPanel", searchPanel)
	panel:SetSize(PANEL_WIDTH, PVEFrame:GetHeight())
	panel:EnableMouse(true)
	ns.SkinWindow(panel, "PremadeViewerLog")

	local function CreatePage(top)
		local page = CreateFrame("Frame", nil, panel)
		page:SetPoint("TOPLEFT", 0, -top)
		page:SetPoint("BOTTOMRIGHT")
		page:SetFrameLevel(panel:GetFrameLevel() + 10)
		return page
	end
	main, options = CreatePage(SEARCH_ROW), CreatePage(SEARCH_ROW)

	CreateRoles()
	CreateDifficulties()
	CreateHideChecks()
	CreateList()
	CreateOptions()

	main.note = main:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	main.note:SetPoint("BOTTOMLEFT", MARGIN, 32)

	-- The buttons stay above both pages.
	local bar = CreatePage(0)
	bar:SetFrameLevel(panel:GetFrameLevel() + 20)
	local buttonWidth = (PANEL_WIDTH - 2 * 10 - 2) / 2
	resetButton = CreateButton(bar, L.RESET, buttonWidth, function()
		if ns.GetPage() == "DUNGEONS" then
			ns.ResetFilter()
		else
			ns.ResetPage()
		end
		ns.RefreshPanel()
	end)
	resetButton:SetPoint("BOTTOMLEFT", 10, 8)
	optionsButton = CreateButton(bar, L.OPTIONS, buttonWidth, function()
		showingOptions = not showingOptions
		ns.RefreshPanel()
	end)
	optionsButton:SetPoint("BOTTOMRIGHT", -10, 8)

	searchPanel:HookScript("OnShow", function()
		ns.SyncRoleFilterIfHiding()
		ns.ApplyTheme() -- the interface addon's colours may not have been ready at load
		QueueUpdate()
	end)
	hooksecurefunc("LFGListSearchPanel_SetCategory", QueueUpdate)
	hooksecurefunc("LFGListUtil_SetSearchEntryTooltip", PlaceGroupTooltip)
	panel:HookScript("OnShow", PlaceRaiderIO)
	panel:HookScript("OnHide", PlaceRaiderIO)
	hooksecurefunc(C_LFGList, "SaveAdvancedFilter", function() ns.RefreshPanel() end)

	panel:RegisterEvent("LFG_LIST_AVAILABILITY_UPDATE")
	panel:RegisterEvent("LFG_ROLE_UPDATE")
	panel:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
	panel:SetScript("OnEvent", function()
		ns.SyncRoleFilterIfHiding()
		ns.RefreshPanel()
	end)

	UpdateVisibility()
end
