local _, ns = ...
local L = ns.L

-- Every page of the group finder other than the dungeons: raids, delves, quests
-- and custom groups. Blizzard's server filter only covers dungeons, so the
-- choices made here are applied to the search results.

local CATEGORY_QUESTS, CATEGORY_RAIDS, CATEGORY_CUSTOM, CATEGORY_DELVES = 1, 3, 6, 121

ns.PAGES = {
	DUNGEONS = { header = L.DUNGEONS, difficulty = true, hideChecks = true },
	RAIDS = { header = L.RAIDS, difficulty = true, abbreviations = true },
	LEGACY = { header = L.LEGACY_RAIDS, difficulty = true, abbreviations = true },
	DELVES = { header = L.DELVES, hideChecks = true },
	QUESTS = { header = L.ZONES },
	CUSTOM = { header = L.ACTIVITIES },
}

ns.RAID_DIFFICULTIES = {
	{ key = "isMythicActivity", name = PLAYER_DIFFICULTY6 },
	{ key = "isHeroicActivity", name = PLAYER_DIFFICULTY2 },
	{ key = "isNormalActivity", name = PLAYER_DIFFICULTY1 },
}

-- The page being shown, or nil where the panel has nothing to offer (PvP).
function ns.GetPage()
	local searchPanel = LFGListFrame.SearchPanel
	local categoryID, filters = searchPanel.categoryID, searchPanel.filters or 0
	if categoryID == GROUP_FINDER_CATEGORY_ID_DUNGEONS then
		return "DUNGEONS"
	end
	if bit.band(searchPanel.preferredFilters or 0, Enum.LFGListFilter.PvE) == 0 then
		return nil
	end
	if categoryID == CATEGORY_RAIDS then
		if bit.band(filters, Enum.LFGListFilter.Recommended) ~= 0 then
			return "RAIDS"
		end
		return "LEGACY"
	elseif categoryID == CATEGORY_DELVES then
		return "DELVES"
	elseif categoryID == CATEGORY_QUESTS then
		return "QUESTS"
	elseif categoryID == CATEGORY_CUSTOM then
		return "CUSTOM"
	end
end

-- What can be ticked on the current page: the game's activity groups, then the
-- activities that belong to none.
function ns.GetEntries()
	local searchPanel = LFGListFrame.SearchPanel
	local categoryID = searchPanel.categoryID
	local filters = bit.bor(searchPanel.preferredFilters or 0, searchPanel.filters or 0)
	local entries = {}
	local function Add(key, name, activityID)
		if not name then return end
		local info = activityID and C_LFGList.GetActivityInfoTable(activityID)
		entries[#entries + 1] = { groupID = key, name = name, mapID = info and info.mapID or 0, activityIDs = { activityID } }
	end
	for _, groupID in ipairs(C_LFGList.GetAvailableActivityGroups(categoryID, filters) or {}) do
		local activityIDs = C_LFGList.GetAvailableActivities(categoryID, groupID, filters)
		Add("g" .. groupID, C_LFGList.GetActivityGroupInfo(groupID), activityIDs and activityIDs[1])
	end
	for _, activityID in ipairs(C_LFGList.GetAvailableActivities(categoryID, 0, filters) or {}) do
		local info = C_LFGList.GetActivityInfoTable(activityID)
		Add("a" .. activityID, info and (info.fullName or info.shortName), activityID)
	end
	if ns.PAGES[ns.GetPage()].abbreviations then
		ns.AssignAbbreviations(entries, ns.db.language)
	end
	return entries
end

-- page is nil before a category is opened: Blizzard builds the menus at load.
local function Choices(page)
	if not page then
		return { entries = {}, difficulties = {} }
	end
	local choices = ns.db.pages[page]
	if not choices then
		choices = { entries = {}, difficulties = {} }
		ns.db.pages[page] = choices
	end
	return choices
end

-- Only what the page still lists counts, so that an old patch's choice hides nothing.
function ns.GetSelectedEntries()
	local choices, selected = Choices(ns.GetPage()), {}
	for _, entry in ipairs(ns.GetEntries()) do
		selected[entry.groupID] = choices.entries[entry.groupID]
	end
	return selected
end

function ns.GetPageDifficulties()
	return Choices(ns.GetPage()).difficulties
end

local function Refilter()
	LFGListSearchPanel_UpdateResultList(LFGListFrame.SearchPanel)
end

function ns.SetEntry(key, checked)
	Choices(ns.GetPage()).entries[key] = checked and true or nil
	Refilter()
end

function ns.SetPageDifficulty(key, checked)
	Choices(ns.GetPage()).difficulties[key] = checked and true or nil
	Refilter()
end

function ns.ResetPage()
	ns.db.pages[ns.GetPage()] = nil
	Refilter()
end

-- During some instance content the game hides group data from addons. What
-- cannot be read never hides a group.
local function CanRead(value)
	return not issecretvalue(value) and (type(value) ~= "table" or canaccesstable(value))
end

local function HasRoomForMe(resultID, roles)
	if not (roles.TANK or roles.HEALER or roles.DAMAGER) then
		return true
	end
	local counts = C_LFGList.GetSearchResultMemberCounts(resultID)
	if not CanRead(counts) or not counts then
		return true
	end
	for role, checked in pairs(roles) do
		local remaining = counts[role .. "_REMAINING"]
		if checked and (not CanRead(remaining) or not remaining or remaining > 0) then
			return true
		end
	end
	return false
end

local function HasMyClass(resultID, numMembers)
	if not CanRead(numMembers) then
		return false
	end
	local _, myClass = UnitClass("player")
	for index = 1, numMembers or 0 do
		local player = C_LFGList.GetSearchResultPlayerInfo(resultID, index)
		if CanRead(player) and player and CanRead(player.classFilename) and player.classFilename == myClass then
			return true
		end
	end
	return false
end

local function Matches(resultID, filter)
	local info = C_LFGList.GetSearchResultInfo(resultID)
	if not CanRead(info) or not info or not CanRead(info.activityIDs) then
		return true
	end
	if filter.roles and not HasRoomForMe(resultID, filter.roles) then
		return false
	end
	if filter.hideClass and HasMyClass(resultID, info.numMembers) then
		return false
	end
	local activityID = info.activityIDs[1]
	if not CanRead(activityID) then
		return true
	end
	local activity = C_LFGList.GetActivityInfoTable(activityID)
	if not activity then
		return true
	end
	if next(filter.entries) then
		local group = activity.groupFinderActivityGroupID
		local key = group and group ~= 0 and "g" .. group or "a" .. activityID
		if not filter.entries[key] then
			return false
		end
	end
	if next(filter.difficulties) then
		for key in pairs(filter.difficulties) do
			if activity[key] then
				return true
			end
		end
		return false
	end
	return true
end

local function FilterResults(searchPanel)
	local page = ns.GetPage()
	if not page or page == "DUNGEONS" or not searchPanel.results then return end

	local filter = { entries = ns.GetSelectedEntries(), difficulties = {} }
	if ns.PAGES[page].difficulty then
		filter.difficulties = ns.GetPageDifficulties()
	end
	if ns.PAGES[page].hideChecks then
		filter.roles = ns.db.hideFullRole and ns.GetRoles() or nil
		filter.hideClass = ns.IsClassHidden()
	end

	local kept = {}
	for _, resultID in ipairs(searchPanel.results) do
		if Matches(resultID, filter) then
			kept[#kept + 1] = resultID
		end
	end
	if #kept == #searchPanel.results then return end
	searchPanel.results = kept
	searchPanel.totalResults = #kept
	LFGListSearchPanel_UpdateResults(searchPanel)
end

function ns.InitRaid()
	ns.db.pages = ns.db.pages or {}
	ns.db.raids, ns.db.raidDifficulties = nil, nil -- version 1.7
	hooksecurefunc("LFGListSearchPanel_UpdateResultList", FilterResults)
end
