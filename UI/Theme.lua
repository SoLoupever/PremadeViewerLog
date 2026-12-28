local _, ns = ...
local L = ns.L

-- "BLIZZARD" keeps the game's own art. Every other theme is one flat look painted
-- with a palette, taken from the interface addon it is named after when it has one.
-- Every themed widget registers a painter; switching theme repaints them all.

local painters = {}
local ellesmere -- EllesmereUI's skinning toolkit, when it lets us use it

local function ModernPalette()
	return {
		background = { 0.05, 0.06, 0.08, 0.96 },
		field = { 0.11, 0.13, 0.17, 1 },
		outline = { 0.18, 0.21, 0.27, 1 },
		border = { 0.35, 0.40, 0.50, 1 },
		accent = { 0.2, 0.73, 1 },
	}
end

local function ElvUIPalette()
	local E = type(ElvUI) == "table" and ElvUI[1]
	local media = E and E.media
	if not (media and media.backdropfadecolor and media.backdropcolor
		and media.bordercolor and media.rgbvaluecolor) then return end
	return {
		background = { unpack(media.backdropfadecolor) },
		field = { unpack(media.backdropcolor) },
		outline = { unpack(media.bordercolor) },
		border = { unpack(media.bordercolor) },
		accent = { unpack(media.rgbvaluecolor) },
		font = media.normFont,
	}
end

local function EllesmerePalette()
	if not ellesmere then return end
	return {
		background = { ellesmere.GetPanelColor() },
		field = { 0.03, 0.04, 0.05, 0.75 },
		outline = { 1, 1, 1, 0.12 },
		border = { 1, 1, 1, 0.18 },
		shell = true,  -- the window itself is drawn by EllesmereUI
		tick = true,   -- a coloured tick rather than a filled square
		whiteLabels = true,
		accent = { ellesmere.GetAccentColor() },
		font = ellesmere.GetFont(),
	}
end

local THEMES = {
	{ value = "BLIZZARD", name = L.THEME_BLIZZARD },
	{ value = "MODERN", name = L.THEME_MODERN, palette = ModernPalette },
	{ value = "ELVUI", name = "ElvUI", palette = ElvUIPalette },
	{ value = "ELLESMERE", name = "EllesmereUI", palette = EllesmerePalette },
}

-- The themes that can be used right now: an interface addon's only when it runs.
function ns.GetThemes()
	local available = {}
	for _, theme in ipairs(THEMES) do
		if not theme.palette or theme.palette() then
			available[#available + 1] = theme
		end
	end
	return available
end

-- Nil means the Blizzard look, also when the chosen addon has been disabled.
local function CurrentPalette()
	for _, theme in ipairs(THEMES) do
		if theme.value == ns.db.theme then
			return theme.palette and theme.palette()
		end
	end
end

local function Register(painter)
	painters[#painters + 1] = painter
	painter(CurrentPalette())
end

function ns.ApplyTheme()
	local palette = CurrentPalette()
	for _, painter in ipairs(painters) do
		painter(palette)
	end
end

local function Fill(owner, layer)
	return owner:CreateTexture(nil, layer)
end

local function Paint(texture, color)
	texture:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
end

-- Four one pixel lines around a region.
local function Outline(owner, region)
	local lines = {}
	local function Line(from, to, width, height)
		local line = Fill(owner, "BORDER")
		line:SetPoint(from, region, from)
		line:SetPoint(to, region, to)
		if width then line:SetWidth(width) end
		if height then line:SetHeight(height) end
		lines[#lines + 1] = line
	end
	Line("TOPLEFT", "TOPRIGHT", nil, 1)
	Line("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1)
	Line("TOPLEFT", "BOTTOMLEFT", 1)
	Line("TOPRIGHT", "BOTTOMRIGHT", 1)
	return lines
end

local function PaintAll(regions, color)
	for _, region in ipairs(regions) do
		region:SetShown(color ~= nil)
		if color then Paint(region, color) end
	end
end

-- Uses the interface addon's font, and puts the original one back afterwards.
function ns.SkinText(text)
	local original
	Register(function(palette)
		local font = palette and palette.font
		if font then
			original = original or { text:GetFont() }
			text:SetFont(font, original[2], original[3])
		elseif original then
			text:SetFont(unpack(original))
			original = nil
		end
	end)
end

function ns.SkinWindow(panel, title)
	local blizzard = CreateFrame("Frame", nil, panel, "DefaultPanelTemplate")
	blizzard:SetAllPoints()
	blizzard:SetFrameLevel(panel:GetFrameLevel())
	blizzard.TitleContainer.TitleText:SetText(title)

	local flat = CreateFrame("Frame", nil, panel)
	flat:SetAllPoints()
	flat:SetFrameLevel(panel:GetFrameLevel())
	local background = Fill(flat, "BACKGROUND")
	background:SetAllPoints()
	local outline = Outline(flat, flat)
	local text = flat:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	text:SetPoint("TOP", 0, -8)
	text:SetText(title)
	ns.SkinText(text)

	-- EllesmereUI's own window art, on a frame of its own so that the other
	-- themes stay untouched. Built the first time the theme is chosen.
	local shell
	local function GetShell()
		if not shell then
			shell = CreateFrame("Frame", nil, panel)
			shell:SetAllPoints()
			shell:SetFrameLevel(panel:GetFrameLevel())
			ellesmere.Shell(shell)
		end
		return shell
	end

	Register(function(palette)
		local opacity = ns.db.opacity / 100
		local useShell = palette and palette.shell and ellesmere.Shell and true or false
		if useShell then
			GetShell():SetAlpha(opacity)
		end
		if shell then
			shell:SetShown(useShell)
		end
		background:SetShown(not useShell)
		blizzard.Bg:SetAlpha(opacity)
		blizzard.TopTileStreaks:SetAlpha(opacity)
		flat:SetShown(palette ~= nil)
		blizzard:SetShown(palette == nil)
		if palette then
			local color = palette.background
			Paint(background, { color[1], color[2], color[3], (color[4] or 1) * opacity })
			PaintAll(outline, not useShell and palette.outline or nil)
		end
	end)
end

function ns.SkinHeader(header)
	local r, g, b = header:GetTextColor()
	local line = Fill(header:GetParent(), "ARTWORK")
	line:SetPoint("LEFT", header, "RIGHT", 8, 0)
	line:SetPoint("RIGHT", header:GetParent(), "RIGHT", -14, 0)
	line:SetHeight(1)
	Register(function(palette)
		line:SetShown(palette ~= nil)
		if palette then
			Paint(line, { palette.accent[1], palette.accent[2], palette.accent[3], 0.3 })
			header:SetTextColor(palette.accent[1], palette.accent[2], palette.accent[3])
		else
			header:SetTextColor(r, g, b)
		end
	end)
	ns.SkinText(header)
end

function ns.SkinCheck(check)
	local box = Fill(check, "BACKGROUND")
	box:SetPoint("TOPLEFT", 4, -4)
	box:SetPoint("BOTTOMRIGHT", -4, 4)
	local border = Outline(check, box)

	Register(function(palette)
		box:SetShown(palette ~= nil)
		PaintAll(border, palette and palette.border)
		for _, texture in ipairs({ check:GetNormalTexture(), check:GetPushedTexture(), check:GetHighlightTexture() }) do
			texture:SetAlpha(palette and 0 or 1)
		end
		local mark = check:GetCheckedTexture()
		mark:ClearAllPoints()
		if palette then
			Paint(box, palette.field)
		end
		local accent = palette and palette.accent
		if accent and not palette.tick then
			mark:SetColorTexture(accent[1], accent[2], accent[3], 1)
			mark:SetPoint("TOPLEFT", 7, -7)
			mark:SetPoint("BOTTOMRIGHT", -7, 7)
		else
			mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
			mark:SetAllPoints()
		end
		local tinted = accent and palette.tick
		mark:SetDesaturated(tinted and true or false)
		if tinted then
			mark:SetVertexColor(accent[1], accent[2], accent[3])
		else
			mark:SetVertexColor(1, 1, 1)
		end
	end)
end

-- The dark field and border shared by buttons and drop-down menus.
local function AddFlatField(widget)
	local background = Fill(widget, "BACKGROUND")
	background:SetAllPoints()
	local border = Outline(widget, widget)
	local hover = Fill(widget, "HIGHLIGHT")
	hover:SetAllPoints()

	return function(palette)
		background:SetShown(palette ~= nil)
		hover:SetShown(palette ~= nil)
		PaintAll(border, palette and palette.border)
		if palette then
			Paint(background, palette.field)
			Paint(hover, { palette.accent[1], palette.accent[2], palette.accent[3], 0.18 })
		end
	end
end

function ns.SkinButton(button)
	local paintField = AddFlatField(button)
	Register(function(palette)
		paintField(palette)
		local white = palette and palette.whiteLabels
		button:SetNormalFontObject(white and "GameFontHighlight" or "GameFontNormal")
		-- Alpha survives the texture swaps Blizzard does when the button is pressed.
		for _, key in ipairs({ "Left", "Middle", "Right" }) do
			if button[key] then
				button[key]:SetAlpha(palette and 0 or 1)
			end
		end
		local highlight = button:GetHighlightTexture()
		if highlight then
			highlight:SetAlpha(palette and 0 or 1)
		end
	end)
end

function ns.SkinDropdown(dropdown)
	local paintField = AddFlatField(dropdown)
	Register(function(palette)
		paintField(palette)
		dropdown.Background:SetAlpha(palette and 0 or 1)
	end)
end

function ns.InitTheme()
	if EllesmereUI and EllesmereUI.RegisterSkin then
		EllesmereUI.RegisterSkin("PremadeViewerLog", function(skin)
			ellesmere = skin
			if skin.OnLooksChanged then
				skin.OnLooksChanged(function() ns.ApplyTheme() end)
			end
			ns.ApplyTheme()
		end)
	end
end
