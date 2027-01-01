local _, ns = ...
local L = ns.L

local WIDTH, MARGIN, MAX_ROWS = 440, 16, 5
local TEXT_WIDTH = WIDTH - 2 * MARGIN

local window, intro, body, question
local shown = {} -- the members in the window

local function Close()
	window:Hide()
	shown = {}
end

local function Stay()
	ns.AcknowledgeAll(shown)
	Close()
end

local function CreateAlert()
	local content
	window, content = ns.CreateWindow("PremadeViewerLogBlacklistAlert", L.ALERT_TITLE, WIDTH, false)
	window:ClearAllPoints()
	window:SetPoint("TOP", 0, -140)
	-- Not closed by Escape: the game also closes such windows by itself, for example
	-- when a full-screen panel opens, and the warning would be lost.

	intro = ns.CreateText(content, "GameFontNormal", TEXT_WIDTH)
	intro:SetPoint("TOPLEFT", MARGIN, -32)
	intro:SetText(L.ALERT_INTRO)
	body = ns.CreateText(content, "GameFontHighlight", TEXT_WIDTH)
	body:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -10)
	question = ns.CreateText(content, "GameFontNormal", TEXT_WIDTH)
	question:SetPoint("TOPLEFT", body, "BOTTOMLEFT", 0, -10)
	question:SetText(L.ALERT_QUESTION)

	local buttonWidth = (TEXT_WIDTH - 8) / 2
	local stay = ns.CreateButton(content, L.STAY, buttonWidth, Stay)
	stay:SetPoint("BOTTOMLEFT", MARGIN, 14)
	local leave = ns.CreateButton(content, L.LEAVE, buttonWidth, function()
		-- Like Blizzard's menu: the game asks to confirm when leaving is costly.
		if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and (IsPartyLFG() or C_PartyInfo.IsPartyWalkIn()) then
			ConfirmOrLeaveParty()
		else
			C_PartyInfo.LeaveParty()
		end
		Stay() -- not announced again if that confirmation is declined
	end)
	leave:SetPoint("BOTTOMRIGHT", -MARGIN, 14)
end

local function Describe(member)
	local entry = member.entry
	local name = ns.Escape(entry.name .. "-" .. entry.realm)
	local color = member.class and RAID_CLASS_COLORS[member.class]
	if color then
		name = "|c" .. color.colorStr .. name .. "|r"
	end
	local lines = { name }
	local reasons = ns.ReasonText(entry)
	if reasons ~= "" then lines[#lines + 1] = reasons end
	-- On one line, so that the window cannot grow off the screen.
	local note = entry.note:gsub("%s+", " ")
	if note ~= "" then lines[#lines + 1] = "|cffbbbbbb" .. ns.Escape(note) .. "|r" end
	return table.concat(lines, "\n")
end

-- Shows these members, with a sound when one of them was not there yet.
function ns.ShowAlert(members)
	if #members == 0 then
		if window and window:IsShown() then Close() end
		return
	end
	if not window then CreateAlert() end

	local before = {}
	if window:IsShown() then
		for _, member in ipairs(shown) do
			before[member.key] = true
		end
	end
	local isNew = false
	local blocks = {}
	for index, member in ipairs(members) do
		isNew = isNew or not before[member.key]
		if index <= MAX_ROWS then
			blocks[#blocks + 1] = Describe(member)
		end
	end
	if #members > MAX_ROWS then
		blocks[#blocks + 1] = L.MORE:format(#members - MAX_ROWS)
	end
	shown = members

	ns.main.ApplyTheme()
	window:Show()
	body:SetText(table.concat(blocks, "\n\n"))
	window:SetHeight(32 + intro:GetStringHeight() + 10 + body:GetStringHeight() + 10
		+ question:GetStringHeight() + 52)
	if isNew then
		window:Raise()
		PlaySound(SOUNDKIT.RAID_WARNING, "Master")
	end
end
