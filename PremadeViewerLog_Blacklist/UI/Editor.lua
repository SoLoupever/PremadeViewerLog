local _, ns = ...
local L = ns.L

local WIDTH, MARGIN, CHECK_SIZE = 370, 16, 22
local NOTE_HEIGHT, NOTE_LETTERS = 70, 200

local window, content, nameBox, realmBox, noteFrame, removeButton
local checks = {}
local editedKey -- the entry being edited, nil for a new one

-- A themed window with a close button, shared by the addon's three windows.
function ns.CreateWindow(name, title, width, closeButton)
	local frame = CreateFrame("Frame", name, UIParent)
	frame:SetSize(width, 200)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("DIALOG")
	frame:SetToplevel(true)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	frame:Hide()
	ns.main.SkinWindow(frame, title)
	if closeButton then
		table.insert(UISpecialFrames, name) -- closes with Escape
	end

	-- The skin would cover anything drawn on the window itself.
	local child = CreateFrame("Frame", nil, frame)
	child:SetAllPoints()
	child:SetFrameLevel(frame:GetFrameLevel() + 10)

	if closeButton then
		local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", 0, 0)
		close:SetFrameLevel(frame:GetFrameLevel() + 520) -- above Blizzard's border art
		close:SetScript("OnClick", function() frame:Hide() end)
	end
	return frame, child
end

function ns.CreateText(parent, font, width)
	local text = parent:CreateFontString(nil, "ARTWORK", font)
	text:SetWidth(width)
	text:SetJustifyH("LEFT")
	text:SetWordWrap(true)
	text:SetNonSpaceWrap(true)
	ns.main.SkinText(text)
	return text
end

function ns.CreateButton(parent, label, width, onClick)
	local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	button:SetSize(width, 22)
	button:SetText(label)
	button:SetScript("OnClick", onClick)
	ns.main.SkinButton(button)
	return button
end

local function Save()
	local name, realm = nameBox:GetText(), realmBox:GetText()
	local note = strtrim(noteFrame.EditBox:GetText())
	local reasons = {}
	for reason, check in pairs(checks) do
		if check:GetChecked() then reasons[reason] = true end
	end
	if name:gsub("%s", "") == "" then
		ns.main.ShowError(L.ERROR_NAME)
	elseif not next(reasons) and note == "" then
		ns.main.ShowError(L.ERROR_REASON)
	elseif not ns.Key(name, realm) then
		ns.main.ShowError(L.ERROR_NOT_READY)
	else
		window:Hide()
		ns.Save(editedKey, name, realm, reasons, note)
	end
end

local function CreateInput(label, y)
	local text = ns.CreateText(content, "GameFontNormal", WIDTH - 2 * MARGIN)
	text:SetPoint("TOPLEFT", MARGIN, y)
	text:SetText(label)
	local box = CreateFrame("EditBox", nil, content, "InputBoxTemplate")
	box:SetSize(WIDTH - 2 * MARGIN - 6, 22)
	box:SetPoint("TOPLEFT", MARGIN + 6, y - 16)
	box:SetAutoFocus(false)
	box:SetScript("OnEscapePressed", function() window:Hide() end)
	return box
end

local function CreateEditor()
	window, content = ns.CreateWindow("PremadeViewerLogBlacklistEditor", L.EDITOR_TITLE, WIDTH, true)

	nameBox = CreateInput(L.NAME, -32)
	realmBox = CreateInput(L.REALM, -74)

	local header = ns.CreateText(content, "GameFontNormal", WIDTH - 2 * MARGIN)
	header:SetPoint("TOPLEFT", MARGIN, -118)
	header:SetText(L.REASONS)

	local y = -134
	for _, reason in ipairs(ns.REASONS) do
		local check = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate")
		check:SetSize(CHECK_SIZE, CHECK_SIZE)
		check:SetPoint("TOPLEFT", MARGIN, y)
		check.Text:SetFontObject("GameFontHighlightSmall")
		check.Text:SetWidth(WIDTH - 2 * MARGIN - CHECK_SIZE)
		check.Text:SetJustifyH("LEFT")
		check.Text:SetText(L["REASON_" .. reason])
		ns.main.SkinCheck(check)
		ns.main.SkinText(check.Text)
		checks[reason] = check
		y = y - 24
	end

	local noteLabel = ns.CreateText(content, "GameFontNormal", WIDTH - 2 * MARGIN)
	noteLabel:SetPoint("TOPLEFT", MARGIN, y - 6)
	noteLabel:SetText(L.NOTE)
	y = y - 28

	noteFrame = CreateFrame("ScrollFrame", nil, content, "InputScrollFrameTemplate")
	noteFrame:SetSize(WIDTH - 2 * MARGIN - 10, NOTE_HEIGHT)
	noteFrame:SetPoint("TOPLEFT", MARGIN + 5, y)
	-- The template measured itself before it had a size.
	noteFrame.EditBox:SetWidth(noteFrame:GetWidth() - 18)
	noteFrame.EditBox:SetMaxLetters(NOTE_LETTERS)
	noteFrame.EditBox:HookScript("OnEscapePressed", function() window:Hide() end)

	window:SetHeight(-y + NOTE_HEIGHT + 52)

	local buttonWidth = (WIDTH - 2 * MARGIN - 12) / 3
	local save = ns.CreateButton(content, L.SAVE, buttonWidth, Save)
	save:SetPoint("BOTTOMLEFT", MARGIN, 14)
	local cancel = ns.CreateButton(content, L.CANCEL, buttonWidth, function() window:Hide() end)
	cancel:SetPoint("LEFT", save, "RIGHT", 6, 0)
	removeButton = ns.CreateButton(content, L.REMOVE, buttonWidth, function()
		window:Hide()
		if editedKey then ns.Remove(editedKey) end
	end)
	removeButton:SetPoint("LEFT", cancel, "RIGHT", 6, 0)
end

-- Without a name the editor opens empty.
function ns.OpenEditor(name, realm)
	if not window then CreateEditor() end
	local key, entry
	if name then
		key, entry = ns.Find(name, realm)
		if not entry then
			local _
			_, name, realm = ns.Key(name, realm)
		end
	end
	editedKey = key
	nameBox:SetText(entry and entry.name or name or "")
	realmBox:SetText(entry and entry.realm or realm or (not name and GetNormalizedRealmName()) or "")
	for reason, check in pairs(checks) do
		check:SetChecked(entry and entry.reasons[reason] or false)
	end
	noteFrame.EditBox:SetText(entry and entry.note or "")
	removeButton:SetShown(entry ~= nil)
	ns.main.ApplyTheme()
	window:Show()
	window:Raise()
end
