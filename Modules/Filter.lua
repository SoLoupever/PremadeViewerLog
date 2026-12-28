local _, ns = ...

-- The panel edits Blizzard's own dungeon filter, which the server applies to the
-- search. An empty list and a full list both mean "no filter" there, so the panel
-- shows both as nothing checked.

local DIFFICULTIES = {
	{ key = "difficultyMythicPlus", name = PLAYER_DIFFICULTY_MYTHIC_PLUS },
	{ key = "difficultyMythic", name = PLAYER_DIFFICULTY6 },
	{ key = "difficultyHeroic", name = PLAYER_DIFFICULTY2 },
	{ key = "difficultyNormal", name = PLAYER_DIFFICULTY1 },
}
ns.DIFFICULTIES = DIFFICULTIES

local function SeasonFilter()
	return bit.bor(Enum.LFGListFilter.CurrentSeason, Enum.LFGListFilter.PvE)
end

local function GetFilterableGroups()
	local groups = {}
	local function Add(filter)
		tAppendAll(groups, C_LFGList.GetAvailableActivityGroups(GROUP_FINDER_CATEGORY_ID_DUNGEONS, filter))
	end
	Add(SeasonFilter())
	Add(bit.bor(Enum.LFGListFilter.CurrentExpansion, Enum.LFGListFilter.NotCurrentSeason, Enum.LFGListFilter.PvE))
	if PlayerIsTimerunning() then
		Add(bit.bor(Enum.LFGListFilter.Timerunning, Enum.LFGListFilter.PvE))
	end
	return groups
end

function ns.GetSeasonDungeons()
	local dungeons = {}
	for _, groupID in ipairs(C_LFGList.GetAvailableActivityGroups(GROUP_FINDER_CATEGORY_ID_DUNGEONS, SeasonFilter())) do
		local name = C_LFGList.GetActivityGroupInfo(groupID)
		if name then
			local activityIDs = C_LFGList.GetAvailableActivities(GROUP_FINDER_CATEGORY_ID_DUNGEONS, groupID, SeasonFilter()) or {}
			local mapID
			for _, activityID in ipairs(activityIDs) do
				local info = C_LFGList.GetActivityInfoTable(activityID)
				if info and info.mapID and info.mapID ~= 0 then
					mapID = info.mapID
					break
				end
			end
			dungeons[#dungeons + 1] = { groupID = groupID, name = name, activityIDs = activityIDs, mapID = mapID or 0 }
		end
	end
	ns.AssignAbbreviations(dungeons, ns.db.language)
	return dungeons
end

function ns.GetSelectedDungeons()
	local selected = {}
	for _, groupID in ipairs(C_LFGList.GetAdvancedFilter().activities) do
		selected[groupID] = true
	end
	for _, groupID in ipairs(GetFilterableGroups()) do
		if not selected[groupID] then
			return selected
		end
	end
	return {}
end

function ns.GetSelectedDifficulties()
	local filter = C_LFGList.GetAdvancedFilter()
	local selected, count = {}, 0
	for _, difficulty in ipairs(DIFFICULTIES) do
		if filter[difficulty.key] then
			selected[difficulty.key] = true
			count = count + 1
		end
	end
	return count < #DIFFICULTIES and selected or {}
end

local function Save(dungeons, difficulties)
	local filter = C_LFGList.GetAdvancedFilter()
	filter.activities = {}
	for groupID, checked in pairs(dungeons) do
		if checked then
			table.insert(filter.activities, groupID)
		end
	end
	for _, difficulty in ipairs(DIFFICULTIES) do
		filter[difficulty.key] = difficulties[difficulty.key] or false
	end
	C_LFGList.SaveAdvancedFilter(filter)
	ns.RefreshResults()
end

function ns.SetDungeon(groupID, checked)
	local dungeons = ns.GetSelectedDungeons()
	dungeons[groupID] = checked or nil
	Save(dungeons, ns.GetSelectedDifficulties())
end

function ns.SetDifficulty(key, checked)
	local difficulties = ns.GetSelectedDifficulties()
	difficulties[key] = checked or nil
	Save(ns.GetSelectedDungeons(), difficulties)
end

function ns.ResetFilter()
	Save({}, {})
end

-- "My class" is one of Blizzard's own filters, so the server does the work.
function ns.IsClassHidden()
	return C_LFGList.GetAdvancedFilter().needsMyClass or false
end

function ns.SetClassHidden(hidden)
	local filter = C_LFGList.GetAdvancedFilter()
	filter.needsMyClass = hidden or false
	C_LFGList.SaveAdvancedFilter(filter)
	ns.RefreshResults()
end

local function GetCheckedRoles()
	local roles, checked = ns.GetRoles(), {}
	for _, role in ipairs(ns.ROLES) do
		if roles[role.key] then
			checked[#checked + 1] = role.key
		end
	end
	return checked
end

local NEEDS = { TANK = "needsTank", HEALER = "needsHealer", DAMAGER = "needsDamage" }

-- With a single checked role, Blizzard's "needs that role" filter does exactly
-- what is wanted. It cannot express "tank OR damage", so with several roles the
-- server filter is left open and HideFullGroups does the work on the results.
function ns.SyncRoleFilter()
	local checked = ns.db.hideFullRole and GetCheckedRoles() or {}
	local single = #checked == 1 and NEEDS[checked[1]]
	local filter = C_LFGList.GetAdvancedFilter()
	local changed = false
	for _, key in pairs(NEEDS) do
		local wanted = key == single
		if (filter[key] or false) ~= wanted then
			filter[key] = wanted
			changed = true
		end
	end
	if changed then
		C_LFGList.SaveAdvancedFilter(filter)
	end
end

-- Keeps the server filter in step when the roles change elsewhere.
function ns.SyncRoleFilterIfHiding()
	if ns.db.hideFullRole then
		ns.SyncRoleFilter()
	end
end

function ns.SetFullRoleHidden(hidden)
	ns.db.hideFullRole = hidden or false
	ns.SyncRoleFilter()
	ns.RefreshResults()
end

local function HasRoom(resultID, checked)
	local counts = C_LFGList.GetSearchResultMemberCounts(resultID)
	if issecretvalue(counts) or not counts or not canaccesstable(counts) then
		return true
	end
	for _, role in ipairs(checked) do
		local remaining = counts[role .. "_REMAINING"]
		if issecretvalue(remaining) or (remaining or 0) > 0 then
			return true
		end
	end
	return false
end

local function HideFullGroups(searchPanel)
	if not ns.db.hideFullRole or searchPanel.categoryID ~= GROUP_FINDER_CATEGORY_ID_DUNGEONS then return end
	local checked = GetCheckedRoles()
	if #checked < 2 or not searchPanel.results then return end

	local kept = {}
	for _, resultID in ipairs(searchPanel.results) do
		if HasRoom(resultID, checked) then
			kept[#kept + 1] = resultID
		end
	end
	if #kept == #searchPanel.results then return end
	searchPanel.results = kept
	searchPanel.totalResults = #kept
	LFGListSearchPanel_UpdateResults(searchPanel)
end

function ns.InitFilter()
	hooksecurefunc("LFGListSearchPanel_UpdateResultList", HideFullGroups)
end

-- Both functions below must run from a real click when they start a search.
function ns.RefreshResults()
	if ns.db.autoSearch then
		ns.Search()
	else
		LFGListSearchPanel_UpdateResultList(LFGListFrame.SearchPanel)
	end
end

-- C_LFGList.Search only works during a real click or key press.
function ns.Search()
	LFGListSearchPanel_DoSearch(LFGListFrame.SearchPanel)
end
