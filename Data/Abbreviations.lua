local _, ns = ...

-- The game only gives dungeon names in the client language, so the English
-- abbreviations are listed here by instance map ID. A dungeon missing from this
-- list falls back to the abbreviation generated from its name.
local ENGLISH_BY_MAP = {
	-- Midnight
	[2805] = "WS",   -- Windrunner Spire
	[2811] = "MT",   -- Magisters' Terrace
	[2813] = "MR",   -- Murder Row
	[2825] = "DON",  -- Den of Nalorakk
	[2859] = "BV",   -- The Blinding Vale
	[2874] = "MC",   -- Maisara Caverns
	[2915] = "NPX",  -- Nexus-Point Xenas
	[2923] = "VSA",  -- Voidscar Arena
	[2993] = "AF",   -- Altar of Fangs
	[3062] = "TS",   -- Thraegar's Stand
	-- Midnight raids
	[1592] = "SF",   -- Sporefall
	[2912] = "VS",   -- The Voidspire
	[2913] = "MQD",  -- March on Quel'Danas
	[2939] = "DR",   -- The Dreamrift
	[2987] = "TG",   -- The Tidebound Grotto
	[3004] = "VA",   -- The Venomous Abyss
	[3051] = "WC",   -- The Worldcore
	[3086] = "GH",   -- The Gearhold
	[3095] = "UOK",  -- The Unbinding of Kith'ix
	-- The War Within
	[2648] = "ROOK", -- The Rookery
	[2649] = "PSF",  -- Priory of the Sacred Flame
	[2651] = "DFC",  -- Darkflame Cleft
	[2652] = "SV",   -- The Stonevault
	[2660] = "ARAK", -- Ara-Kara, City of Echoes
	[2661] = "BREW", -- Cinderbrew Meadery
	[2662] = "DAWN", -- The Dawnbreaker
	[2669] = "COT",  -- City of Threads
	[2773] = "FLOOD", -- Operation: Floodgate
	[2830] = "EDA",  -- Eco-Dome Al'dani
	-- Dragonflight
	[2451] = "ULD",  -- Uldaman: Legacy of Tyr
	[2515] = "AV",   -- The Azure Vault
	[2516] = "NO",   -- The Nokhud Offensive
	[2519] = "NELT", -- Neltharus
	[2520] = "BH",   -- Brackenhide Hollow
	[2521] = "RLP",  -- Ruby Life Pools
	[2526] = "AA",   -- Algeth'ar Academy
	[2527] = "HOI",  -- Halls of Infusion
	-- Shadowlands
	[2284] = "SD",   -- Sanguine Depths
	[2285] = "SOA",  -- Spires of Ascension
	[2286] = "NW",   -- The Necrotic Wake
	[2287] = "HOA",  -- Halls of Atonement
	[2289] = "PF",   -- Plaguefall
	[2290] = "MISTS", -- Mists of Tirna Scithe
	[2291] = "DOS",  -- De Other Side
	[2293] = "TOP",  -- Theater of Pain
	-- Battle for Azeroth
	[1594] = "ML",   -- The MOTHERLODE!!
	[1754] = "FH",   -- Freehold
	[1762] = "KR",   -- Kings' Rest
	[1763] = "AD",   -- Atal'Dazar
	[1771] = "TD",   -- Tol Dagor
	[1822] = "SIEGE", -- Siege of Boralus
	[1841] = "UNDR", -- The Underrot
	[1862] = "WM",   -- Waycrest Manor
	[1864] = "SOTS", -- Shrine of the Storm
	[1877] = "TOS",  -- Temple of Sethraliss
	-- Legion
	[1456] = "EOA",  -- Eye of Azshara
	[1458] = "NL",   -- Neltharion's Lair
	[1466] = "DHT",  -- Darkheart Thicket
	[1477] = "HOV",  -- Halls of Valor
	[1492] = "MOS",  -- Maw of Souls
	[1493] = "VOTW", -- Vault of the Wardens
	[1501] = "BRH",  -- Black Rook Hold
	[1516] = "ARC",  -- The Arcway
	[1571] = "COS",  -- Court of Stars
	[1677] = "CEN",  -- Cathedral of Eternal Night
	[1753] = "SEAT", -- Seat of the Triumvirate
	-- Older dungeons
	[643] = "TOTT",  -- Throne of the Tides
	[657] = "VP",    -- The Vortex Pinnacle
	[658] = "POS",   -- Pit of Saron
	[670] = "GB",    -- Grim Batol
	[725] = "SC",    -- The Stonecore
	[960] = "TJS",   -- Temple of the Jade Serpent
	[1175] = "BSM",  -- Bloodmaul Slag Mines
	[1176] = "SBG",  -- Shadowmoon Burial Grounds
	[1195] = "ID",   -- Iron Docks
	[1208] = "GD",   -- Grimrail Depot
	[1209] = "SR",   -- Skyreach
	[1279] = "EB",   -- The Everbloom
}

-- Mega-dungeons whose two halves share one map ID, listed by activity ID.
local ENGLISH_BY_ACTIVITY = {
	[471] = "LOWR",  -- Lower Karazhan
	[473] = "UPPR",  -- Upper Karazhan
	[679] = "YARD",  -- Operation: Mechagon - Junkyard
	[683] = "WORK",  -- Operation: Mechagon - Workshop
	[1016] = "STRT", -- Tazavesh: Streets of Wonder
	[1017] = "GMBT", -- Tazavesh: So'leah's Gambit
	[1247] = "FALL", -- Dawn of the Infinite: Galakrond's Fall
	[1248] = "RISE", -- Dawn of the Infinite: Murozond's Rise
}

local MAX_LETTERS = 5
local SINGLE_WORD_LETTERS = 4
local UTF8_CHAR = "[%z\1-\127\194-\244][\128-\191]*"

local SMALL_WORDS = {}
for word in ([[
	the of and a an to in at s
	le la les l un une de du des d et à au aux en
	der die das des dem den von vom zu zum zur und im
	el los las del y
	il lo gli i di della delle dello dei degli e
	o os as do da dos das
]]):gmatch("%S+") do
	SMALL_WORDS[word] = true
end

local UNACCENTED = {}
for base, letters in pairs({
	A = "ÀÁÂÃÄÅàáâãäå", C = "Çç", E = "ÈÉÊËèéêë", I = "ÌÍÎÏìíîï",
	N = "Ññ", O = "ÒÓÔÕÖòóôõö", OE = "Œœ", U = "ÙÚÛÜùúûü",
}) do
	for letter in letters:gmatch(UTF8_CHAR) do
		UNACCENTED[letter] = base
	end
end

local CYRILLIC_UPPER = {}
do
	local upper, lower = {}, {}
	for letter in ("АБВГДЕЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ"):gmatch(UTF8_CHAR) do upper[#upper + 1] = letter end
	for letter in ("абвгдежзийклмнопрстуфхцчшщъыьэюя"):gmatch(UTF8_CHAR) do lower[#lower + 1] = letter end
	for index, letter in ipairs(lower) do
		CYRILLIC_UPPER[letter] = upper[index]
	end
end

local function UpperLetter(letter)
	return UNACCENTED[letter] or CYRILLIC_UPPER[letter] or letter:upper()
end

local function FirstLetters(word, count)
	local letters = {}
	for letter in word:gmatch(UTF8_CHAR) do
		letters[#letters + 1] = UpperLetter(letter)
		if #letters == count then break end
	end
	return table.concat(letters)
end

-- extraLetters lengthens the last word, to tell apart two dungeons that share initials.
local function Generate(name, extraLetters)
	extraLetters = extraLetters or 0
	local cleaned = name:gsub("%b()", " "):gsub("’", " "):gsub("[%s%p]+", " ")

	local words = {}
	for word in cleaned:gmatch("%S+") do
		if not SMALL_WORDS[word:lower()] then
			words[#words + 1] = word
		end
	end

	if #words == 0 then
		return name
	elseif #words == 1 then
		return FirstLetters(words[1], SINGLE_WORD_LETTERS + extraLetters)
	end

	local parts = {}
	local count = math.min(#words, MAX_LETTERS)
	for index = 1, count do
		parts[index] = FirstLetters(words[index], index == count and 1 + extraLetters or 1)
	end
	return table.concat(parts)
end

local function FindEnglish(dungeon)
	for _, activityID in ipairs(dungeon.activityIDs) do
		if ENGLISH_BY_ACTIVITY[activityID] then
			return ENGLISH_BY_ACTIVITY[activityID]
		end
	end
	return ENGLISH_BY_MAP[dungeon.mapID]
end

local function IsEnglishClient()
	local locale = GetLocale()
	return locale == "enUS" or locale == "enGB"
end

-- Sets dungeon.abbreviation on every entry of the list, without duplicates.
function ns.AssignAbbreviations(dungeons, language)
	local useEnglish = language == "ENGLISH" or IsEnglishClient()
	for _, dungeon in ipairs(dungeons) do
		dungeon.abbreviation = useEnglish and FindEnglish(dungeon) or Generate(dungeon.name)
	end

	for extraLetters = 1, 3 do
		local uses = {}
		for _, dungeon in ipairs(dungeons) do
			uses[dungeon.abbreviation] = (uses[dungeon.abbreviation] or 0) + 1
		end
		for _, dungeon in ipairs(dungeons) do
			if uses[dungeon.abbreviation] > 1 then
				dungeon.abbreviation = Generate(dungeon.name, extraLetters)
			end
		end
	end
end
