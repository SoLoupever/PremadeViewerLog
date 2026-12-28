local _, ns = ...
local L = ns.L

-- Keeps the groups that declined us visible: a red row in the search, also after
-- a reload, and a chat message when it happens. Blizzard only remembers it until
-- the interface is reloaded.

local MEMORY_SECONDS = 2 * 60 * 60
local marks = {} -- [entry] = our frame

local function GetPartyGUID(resultID)
	local info = C_LFGList.GetSearchResultInfo(resultID)
	if issecretvalue(info) or not info or not canaccesstable(info) then return end
	-- The identifier itself can be hidden, and a hidden value cannot be a table key.
	if issecretvalue(info.partyGUID) then return end
	return info.partyGUID
end

local function IsDeclined(resultID)
	local partyGUID = GetPartyGUID(resultID)
	local when = partyGUID and ns.db.declines[partyGUID]
	if when and time() - when < MEMORY_SECONDS then
		return true
	end
	local _, status = C_LFGList.GetApplicationInfo(resultID)
	return not issecretvalue(status) and status == "declined"
end

local function CreateMark(entry)
	local mark = CreateFrame("Frame", nil, entry)
	mark:SetAllPoints()
	local background = mark:CreateTexture(nil, "BACKGROUND")
	background:SetPoint("TOPLEFT", 3, -2)
	background:SetPoint("BOTTOMRIGHT", -3, 0)
	background:SetColorTexture(0.8, 0.05, 0.05, 0.3)
	mark.label = mark:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	mark.label:SetPoint("BOTTOMRIGHT", -12, 4)
	mark.label:SetText(L.DECLINED)
	mark.label:SetTextColor(1, 0.25, 0.25)
	marks[entry] = mark
	return mark
end

local function UpdateMark(entry)
	local declined = entry.resultID and IsDeclined(entry.resultID)
	local mark = marks[entry]
	if not declined then
		if mark then mark:Hide() end
		return
	end
	mark = mark or CreateMark(entry)
	mark:Show()
	-- Right after the refusal Blizzard writes it on the row itself.
	mark.label:SetShown(not (entry.PendingLabel and entry.PendingLabel:IsShown()))
end

local function OnStatusChanged(_, _, resultID, status, _, groupName)
	if issecretvalue(status) or status ~= "declined" then return end
	local partyGUID = GetPartyGUID(resultID)
	if partyGUID then
		ns.db.declines[partyGUID] = time()
	end
	if not issecretvalue(groupName) and groupName then
		ns.Print(L.DECLINED_BY:format(groupName))
	end
end

function ns.InitDeclined()
	ns.db.declines = ns.db.declines or {}
	for partyGUID, when in pairs(ns.db.declines) do
		if time() - when >= MEMORY_SECONDS then
			ns.db.declines[partyGUID] = nil
		end
	end

	local frame = CreateFrame("Frame")
	frame:RegisterEvent("LFG_LIST_APPLICATION_STATUS_UPDATED")
	frame:SetScript("OnEvent", OnStatusChanged)
	hooksecurefunc("LFGListSearchEntry_Update", UpdateMark)
end
