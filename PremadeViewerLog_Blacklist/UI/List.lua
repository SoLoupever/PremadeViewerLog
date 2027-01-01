local _, ns = ...
local L = ns.L

local WIDTH, HEIGHT, MARGIN = 430, 380, 14
local BUTTON_WIDTH, SCROLL_BAR_ROOM = 90, 18
local ROW_WIDTH = WIDTH - 2 * MARGIN - SCROLL_BAR_ROOM
local TEXT_WIDTH = ROW_WIDTH - 2 * BUTTON_WIDTH - 12

local window, scroll, child, empty
local rows = {}

local function GetRow(index)
	local row = rows[index]
	if not row then
		row = CreateFrame("Frame", nil, child)
		row:SetWidth(ROW_WIDTH)
		row.name = ns.CreateText(row, "GameFontHighlight", TEXT_WIDTH)
		row.name:SetPoint("TOPLEFT", 0, -4)
		row.reasons = ns.CreateText(row, "GameFontDisableSmall", TEXT_WIDTH)
		row.reasons:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
		row.remove = ns.CreateButton(row, L.REMOVE, BUTTON_WIDTH, function() ns.Remove(row.key) end)
		row.remove:SetPoint("RIGHT", 0, 0)
		row.edit = ns.CreateButton(row, L.EDIT, BUTTON_WIDTH, function()
			local entry = ns.db.players[row.key]
			ns.OpenEditor(entry.name, entry.realm)
		end)
		row.edit:SetPoint("RIGHT", row.remove, "LEFT", -4, 0)
		rows[index] = row
	end
	return row
end

function ns.RefreshList()
	if not window or not window:IsShown() then return end
	local keys = {}
	for key in pairs(ns.db.players) do
		keys[#keys + 1] = key
	end
	table.sort(keys, function(a, b) return strlower(a) < strlower(b) end)

	local height = 0
	for index, key in ipairs(keys) do
		local entry = ns.db.players[key]
		local row = GetRow(index)
		row.key = key
		row.name:SetText(ns.Escape(entry.name .. "-" .. entry.realm))
		row.reasons:SetText(ns.ReasonText(entry))
		local rowHeight = math.max(32, row.name:GetStringHeight() + row.reasons:GetStringHeight() + 10)
		row:SetHeight(rowHeight)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -height)
		row:Show()
		height = height + rowHeight
	end
	for index = #keys + 1, #rows do
		rows[index]:Hide()
	end
	child:SetHeight(math.max(height, 1))
	empty:SetShown(#keys == 0)
end

local function CreateList()
	local content
	window, content = ns.CreateWindow("PremadeViewerLogBlacklistList", L.LIST_TITLE, WIDTH, true)
	window:SetHeight(HEIGHT)

	scroll = CreateFrame("ScrollFrame", nil, content, "ScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", MARGIN, -30)
	scroll:SetSize(ROW_WIDTH, HEIGHT - 76)
	if scroll.ScrollBar then
		scroll.ScrollBar:SetHideIfUnscrollable(true)
	end
	child = CreateFrame("Frame", nil, scroll)
	child:SetSize(ROW_WIDTH, 1)
	scroll:SetScrollChild(child)

	empty = ns.CreateText(content, "GameFontDisable", WIDTH - 2 * MARGIN)
	empty:SetPoint("TOPLEFT", MARGIN, -44)
	empty:SetJustifyH("CENTER")
	empty:SetText(L.LIST_EMPTY)

	local add = ns.CreateButton(content, L.ADD, 160, function() ns.OpenEditor() end)
	add:SetPoint("BOTTOM", 0, 12)
end

function ns.OpenList()
	if not window then CreateList() end
	ns.main.ApplyTheme()
	window:Show()
	window:Raise()
	ns.RefreshList()
end

function ns.InitList()
	SLASH_PVLBLACKLIST1 = "/pvlb"
	SLASH_PVLBLACKLIST2 = "/pvlblacklist"
	SlashCmdList.PVLBLACKLIST = ns.OpenList
end
