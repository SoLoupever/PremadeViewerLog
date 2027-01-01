local _, ns = ...
local L = ns.L

local MENUS = {
	"PLAYER", "PARTY", "RAID_PLAYER", "RAID", "ENEMY_PLAYER", "FRIEND", "FRIEND_OFFLINE",
	"GUILD", "GUILD_OFFLINE", "CHAT_ROSTER", "COMMUNITIES_WOW_MEMBER", "COMMUNITIES_GUILD_MEMBER",
	"TARGET", "FOCUS", "RECENT_ALLY", "RECENT_ALLY_OFFLINE",
}

-- Name and realm of the player the menu is about, nil when there is no one to block.
local function GetPlayer(contextData)
	local unit, name, realm = contextData.unit, nil, nil
	if unit then
		local isPlayer = UnitIsPlayer(unit)
		if ns.IsSecret(isPlayer) or not isPlayer then return end
		name, realm = UnitNameUnmodified(unit)
	else
		name, realm = contextData.name, contextData.surname
	end
	if ns.IsSecret(name) or ns.IsSecret(realm) then return end
	if not name or name == UNKNOWNOBJECT then return end
	local key
	key, name, realm = ns.Key(name, realm)
	local own = ns.OwnKey()
	if not key or not own or strlower(key) == strlower(own) then return end
	return name, realm
end

local function AddEntries(_, rootDescription, contextData)
	if not contextData then return end
	local name, realm = GetPlayer(contextData)
	if not name then return end

	rootDescription:CreateDivider()
	rootDescription:CreateTitle("PremadeViewerLog")
	local key = ns.Find(name, realm)
	if key then
		rootDescription:CreateButton(L.MENU_EDIT, function() ns.OpenEditor(name, realm) end)
		rootDescription:CreateButton(L.MENU_REMOVE, function() ns.Remove(key) end)
	else
		rootDescription:CreateButton(L.MENU_BLOCK, function() ns.OpenEditor(name, realm) end)
	end
end

function ns.InitMenu()
	for _, which in ipairs(MENUS) do
		Menu.ModifyMenu("MENU_UNIT_" .. which, AddEntries)
	end
end
