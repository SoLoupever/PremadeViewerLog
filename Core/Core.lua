local addonName, ns = ...
PremadeViewerLog = ns -- used by companion addons for the theme

ns.DEFAULTS = {
	language = "CLIENT", -- "CLIENT" or "ENGLISH"
	autoRoleCheck = true,
	oneClickSignUp = true,
	autoSearch = true,
	hideFullRole = false,
	opacity = 100, -- percent, window background only
	theme = "BLIZZARD", -- "BLIZZARD" or "MODERN"
}

ns.ROLES = {
	{ key = "TANK", name = TANK, atlas = "UI-LFG-RoleIcon-Tank" },
	{ key = "HEALER", name = HEALER, atlas = "UI-LFG-RoleIcon-Healer" },
	{ key = "DAMAGER", name = DAMAGER, atlas = "UI-LFG-RoleIcon-DPS" },
}

function ns.Print(message)
	print("|cff33bbffPremadeViewerLog|r : " .. message)
end

function ns.ShowError(message)
	UIErrorsFrame:AddMessage(message, 1, 0.1, 0.1)
end

-- The checked roles are the game's own, so Blizzard's sign up window and
-- role checks always use the same ones as the panel.
function ns.GetRoles()
	local _, tank, healer, damager = GetLFGRoles()
	local canTank, canHeal, canDamage = C_LFGList.GetAvailableRoles()
	return {
		TANK = (tank and canTank) or false,
		HEALER = (healer and canHeal) or false,
		DAMAGER = (damager and canDamage) or false,
	}, {
		TANK = canTank or false,
		HEALER = canHeal or false,
		DAMAGER = canDamage or false,
	}
end

function ns.SetRole(role, checked)
	if InCombatLockdown() then
		ns.ShowError(ns.L.NO_COMBAT)
		return
	end
	local roles = ns.GetRoles()
	roles[role] = checked
	local leader = GetLFGRoles()
	SetLFGRoles(leader, roles.TANK, roles.HEALER, roles.DAMAGER)
	if ns.db.hideFullRole then
		ns.SyncRoleFilter()
		ns.RefreshResults()
	end
end

EventUtil.ContinueOnAddOnLoaded(addonName, function()
	PremadeViewerLogDB = PremadeViewerLogDB or {}
	ns.db = PremadeViewerLogDB
	-- 1.8 turns the automatic role check on once, also for existing settings.
	if not ns.db.roleCheckEnabled then
		ns.db.autoRoleCheck, ns.db.roleCheckEnabled = true, true
	end
	for key, value in pairs(ns.DEFAULTS) do
		if ns.db[key] == nil then
			ns.db[key] = value
		end
	end
	ns.InitTheme()
	ns.InitSignUp()
	ns.InitFilter()
	ns.InitRaid()
	ns.InitLeader()
	ns.InitDeclined()
	ns.InitBrowse()
	ns.InitPanel()
	ns.InitOptions()
end)
