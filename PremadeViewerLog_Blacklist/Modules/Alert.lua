local _, ns = ...

-- Which blacklisted players are in the group and still have to be announced.
local acknowledged = {} -- by stored key, until they leave the group or I do
local pending = false

-- The listed players of the group, and whether every member's name was readable.
local function GetListedMembers()
	local listed, complete = {}, true
	if not IsInGroup() then return listed, complete end
	local raid = IsInRaid()
	local own = ns.OwnKey()
	if not own then return listed, false end
	for index = 1, raid and GetNumGroupMembers() or 4 do
		local unit = (raid and "raid" or "party") .. index
		if UnitExists(unit) then
			local name, realm = UnitNameUnmodified(unit)
			if ns.IsSecret(name) or ns.IsSecret(realm) or not name or name == "" or name == UNKNOWNOBJECT then
				complete = false -- a later event brings the name
			else
				local key, entry = ns.Find(name, realm)
				if key and ns.Key(name, realm) ~= own then
					local _, class = UnitClass(unit)
					if ns.IsSecret(class) then class = nil end
					listed[#listed + 1] = { key = key, entry = entry, class = class }
				end
			end
		end
	end
	return listed, complete
end

function ns.ScanGroup()
	if not ns.db then return end
	local listed, complete = GetListedMembers()
	-- Whoever has left is announced again next time. Not decided while names are missing.
	if complete then
		local present = {}
		for _, member in ipairs(listed) do
			present[member.key] = true
		end
		for key in pairs(acknowledged) do
			if not present[key] then acknowledged[key] = nil end
		end
	end
	local waiting = {}
	for _, member in ipairs(listed) do
		if not acknowledged[member.key] then
			waiting[#waiting + 1] = member
		end
	end
	ns.ShowAlert(waiting)
end

function ns.Acknowledge(key)
	for _, member in ipairs((GetListedMembers())) do
		if member.key == key then
			acknowledged[key] = true
		end
	end
end

function ns.Forget(key)
	acknowledged[key] = nil
end

-- Roster events come in bursts: one scan for all of them.
local function QueueScan()
	if pending then return end
	pending = true
	C_Timer.After(0.5, function()
		pending = false
		ns.ScanGroup()
	end)
end

function ns.InitAlert()
	local events = CreateFrame("Frame")
	events:RegisterEvent("GROUP_ROSTER_UPDATE")
	events:RegisterEvent("PLAYER_ENTERING_WORLD")
	events:RegisterEvent("UNIT_NAME_UPDATE")
	events:SetScript("OnEvent", function(_, event, unit)
		if event == "UNIT_NAME_UPDATE" and not (unit and not ns.IsSecret(unit) and (unit:find("^party%d") or unit:find("^raid%d"))) then return end
		QueueScan()
	end)
	QueueScan()
end

function ns.AcknowledgeAll(members)
	for _, member in ipairs(members) do
		acknowledged[member.key] = true
	end
end
