local addonName, ns = ...
local L = ns.L

ns.REASONS = { "BAD_DPS", "TOXIC", "NO_STRATS", "OTHER" }

-- Secret values (instances, PvP) cannot be compared, concatenated or used as keys.
function ns.IsSecret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

-- Text typed by the user is shown as it is, without colour codes or links.
function ns.Escape(text)
	return (text:gsub("|", "||"))
end

-- The player's own realm when none is given. Nil while the game does not know it yet.
local function NormalizeRealm(realm)
	realm = (realm or ""):gsub("[%s%-]", "")
	if realm ~= "" then return realm end
	realm = GetNormalizedRealmName()
	if realm and realm ~= "" then return realm end
end

-- Returns the key, the name and the realm. Also accepts "Name-Realm" as the name.
function ns.Key(name, realm)
	name = (name or ""):gsub("%s", "")
	local first, rest = name:match("^([^%-]*)%-(.*)$")
	if first then
		name = first
		-- A realm typed with the name wins over the one already filled in.
		if rest ~= "" then realm = rest end
	end
	realm = NormalizeRealm(realm)
	if name == "" or not realm then return end
	return name .. "-" .. realm, name, realm
end

function ns.OwnKey()
	return (ns.Key(UnitNameUnmodified("player")))
end

-- The stored key and entry. The case is ignored for names typed by hand.
function ns.Find(name, realm)
	local key = ns.Key(name, realm)
	if not key or not ns.db then return end
	local players = ns.db.players
	if players[key] then
		return key, players[key]
	end
	local lower = strlower(key)
	for stored, entry in pairs(players) do
		if strlower(stored) == lower then
			return stored, entry
		end
	end
end

-- oldKey is the entry being edited, which moves when the name or realm changed.
function ns.Save(oldKey, name, realm, reasons, note)
	local key
	key, name, realm = ns.Key(name, realm)
	if not key then return end
	local players = ns.db.players
	local old = oldKey and players[oldKey]
	local existingKey, existing = ns.Find(name, realm)
	-- Landing on another entry (added or renamed onto it) keeps what it already said.
	if existing and existingKey ~= oldKey then
		for reason in pairs(existing.reasons) do
			reasons[reason] = true
		end
		if note == "" then note = existing.note end
	end
	local added = (old and old.added) or (existing and existing.added) or time()
	if oldKey then players[oldKey] = nil end
	if existingKey then players[existingKey] = nil end
	players[key] = { name = name, realm = realm, reasons = reasons, note = note, added = added }
	ns.OnSaved(key, not existing)
	return key
end

function ns.Remove(key)
	ns.db.players[key] = nil
	ns.OnRemoved(key)
end

function ns.ReasonText(entry)
	local names = {}
	for _, reason in ipairs(ns.REASONS) do
		if entry.reasons[reason] then
			names[#names + 1] = L["REASON_" .. reason]
		end
	end
	return table.concat(names, ", ")
end

function ns.OnSaved(key, isNew)
	-- Someone blocked while already in the group needs no warning about it.
	if isNew then ns.Acknowledge(key) end
	ns.ScanGroup()
	ns.RefreshList()
end

function ns.OnRemoved(key)
	ns.Forget(key)
	ns.ScanGroup()
	ns.RefreshList()
end

EventUtil.ContinueOnAddOnLoaded(addonName, function()
	-- Versions of the main addon before the companion support do not share their theme.
	if not (PremadeViewerLog and PremadeViewerLog.SkinWindow) then
		print("|cffff4040PremadeViewerLog Blacklist|r : " .. L.OLD_MAIN)
		return
	end
	ns.main = PremadeViewerLog
	PremadeViewerLog_BlacklistDB = PremadeViewerLog_BlacklistDB or {}
	ns.db = PremadeViewerLog_BlacklistDB
	ns.db.players = ns.db.players or {}
	ns.InitMenu()
	ns.InitAlert()
	ns.InitList()
end)
