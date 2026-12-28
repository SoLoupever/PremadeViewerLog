local _, ns = ...
local L = ns.L

local function GetSignUpError(roles)
	local queueMessage = LFGListUtil_GetActiveQueueMessage(true)
	local _, numActiveApplications = C_LFGList.GetNumApplications()
	if queueMessage then
		return queueMessage
	elseif not LFGListUtil_IsAppEmpowered() then
		return LFG_LIST_APP_UNEMPOWERED
	elseif IsInGroup(LE_PARTY_CATEGORY_HOME) and C_LFGList.IsCurrentlyApplying() then
		return LFG_LIST_APP_CURRENTLY_APPLYING
	elseif numActiveApplications >= MAX_LFG_LIST_APPLICATIONS then
		return LFG_LIST_HIT_MAX_APPLICATIONS:format(MAX_LFG_LIST_APPLICATIONS)
	elseif GroupHasOfflineMember(LE_PARTY_CATEGORY_HOME) then
		return LFG_LIST_OFFLINE_MEMBER
	elseif not (roles.TANK or roles.HEALER or roles.DAMAGER) then
		return LFG_LIST_MUST_SELECT_ROLE
	end
end

-- During some instance content the game hides group data from addons.
local function GetReadableResult(resultID)
	local info = C_LFGList.GetSearchResultInfo(resultID)
	if issecretvalue(info) or not info or not canaccesstable(info) or issecretvalue(info.activityIDs) then
		return nil
	end
	return info
end

-- C_LFGList.ApplyToGroup only works during a real click, so this has to run
-- directly from the click on the group.
local function OnEntryPreClick(entry, button)
	if button ~= "LeftButton" or IsShiftKeyDown() or not ns.db.oneClickSignUp then return end
	if not ns.GetPage() then return end
	-- While the group is listed, the other groups can be looked at, not joined.
	if C_LFGList.HasActiveEntryInfo() then return end

	local resultID = entry.resultID
	local info = resultID and GetReadableResult(resultID)
	if not info or info.censored or not LFGListSearchPanelUtil_CanSelectResult(resultID) then return end

	local roles = ns.GetRoles()
	local errorText = GetSignUpError(roles)
	if errorText then
		ns.ShowError(errorText)
		return
	end

	-- Like Blizzard's window: a note written for one dungeon is not sent to another.
	if LFGListApplicationDialog.activityID ~= info.activityIDs[1] then
		C_LFGList.ClearApplicationTextFields()
	end

	C_LFGList.ApplyToGroup(resultID, roles.TANK, roles.HEALER, roles.DAMAGER)
	PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
	if LFGListApplicationDialog:IsShown() then
		StaticPopupSpecial_Hide(LFGListApplicationDialog)
	end

	local names = {}
	for _, role in ipairs(ns.ROLES) do
		if roles[role.key] then
			names[#names + 1] = role.name
		end
	end
	ns.Print(L.APPLIED:format(table.concat(names, ", ")))
end

local waitingForCombatEnd = false

local function AcceptRoleCheck()
	if not ns.db.autoRoleCheck or IsShiftKeyDown() then return end
	if not LFDRoleCheckPopup:IsShown() then return end
	if not LFDRoleCheckPopupAcceptButton:IsEnabled() then
		ns.Print(L.ROLE_CHECK_NO_ROLE)
		return
	end
	if InCombatLockdown() then
		waitingForCombatEnd = true
		return
	end
	LFDRoleCheckPopupAcceptButton:Click()
	ns.Print(L.ROLE_CHECK_ACCEPTED)
end

function ns.InitSignUp()
	local hookedEntries = {}
	hooksecurefunc("LFGListSearchEntry_Update", function(entry)
		if not hookedEntries[entry] then
			hookedEntries[entry] = true
			entry:HookScript("PreClick", OnEntryPreClick)
		end
	end)

	LFDRoleCheckPopup:HookScript("OnShow", function()
		-- Wait for Blizzard to finish opening the window before closing it.
		C_Timer.After(0, AcceptRoleCheck)
	end)

	local frame = CreateFrame("Frame")
	frame:RegisterEvent("PLAYER_REGEN_ENABLED")
	frame:SetScript("OnEvent", function()
		if waitingForCombatEnd then
			waitingForCombatEnd = false
			AcceptRoleCheck()
		end
	end)
end
