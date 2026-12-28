local _, ns = ...

-- Puts Blizzard's leader crown on the leader's icon in the dungeon search results.

local ROLE_ATLASES = {
	TANK = "groupfinder-icon-role-micro-tank",
	HEALER = "groupfinder-icon-role-micro-heal",
	DAMAGER = "groupfinder-icon-role-micro-dps",
}

local crowns = {} -- [entry] = our texture, kept here to leave Blizzard's frames untouched

local function IsReadable(value)
	return not issecretvalue(value) and value ~= nil
end

local function FindLeader(resultID)
	local info = C_LFGList.GetSearchResultInfo(resultID)
	if not IsReadable(info) or not canaccesstable(info) or not IsReadable(info.numMembers) then return end
	for index = 1, info.numMembers do
		local player = C_LFGList.GetSearchResultPlayerInfo(resultID, index)
		if IsReadable(player) and canaccesstable(player) and IsReadable(player.isLeader) and player.isLeader then
			return player
		end
	end
end

local function HasAtlas(texture, atlas)
	local current = texture:IsShown() and texture:GetAtlas()
	return IsReadable(current) and current ~= false and current:lower() == atlas:lower()
end

-- Blizzard does not say which icon is which member, so the leader's is found by
-- its class colour and role.
local function FindIcon(display, player)
	if not IsReadable(player.classFilename) or not IsReadable(player.assignedRole) then return end
	local classAtlas = "groupfinder-icon-class-color-" .. player.classFilename
	local roleAtlas = ROLE_ATLASES[player.assignedRole]
	for _, icon in ipairs(display.Icons) do
		if icon:IsShown() and HasAtlas(icon.ClassCircle, classAtlas)
			and (not roleAtlas or HasAtlas(icon.RoleIcon, roleAtlas)) then
			return icon
		end
	end
end

local function UpdateCrown(entry)
	local crown = crowns[entry]
	if crown then
		crown:Hide()
	end

	local display = entry.DataDisplay and entry.DataDisplay.Enumerate
	if not entry.resultID or not display or not display:IsVisible() then return end
	local player = FindLeader(entry.resultID)
	local icon = player and FindIcon(display, player)
	if not icon then return end

	if not crown then
		local holder = CreateFrame("Frame", nil, display)
		holder:SetAllPoints()
		holder:SetFrameLevel(display:GetFrameLevel() + 5)
		crown = holder:CreateTexture(nil, "OVERLAY")
		crown:SetAtlas("groupfinder-icon-leader")
		crown:SetSize(14, 9)
		crowns[entry] = crown
	end
	crown:ClearAllPoints()
	crown:SetPoint("BOTTOM", icon, "TOP", 0, -3)
	crown:Show()
end

function ns.InitLeader()
	hooksecurefunc("LFGListSearchEntry_Update", UpdateCrown)
end
