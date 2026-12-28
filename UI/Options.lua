local _, ns = ...

-- The options themselves are drawn inside the panel (see Panel.lua).
function ns.InitOptions()
	SLASH_PREMADEVIEWERLOG1 = "/pvl"
	SLASH_PREMADEVIEWERLOG2 = "/premadeviewerlog"
	SlashCmdList.PREMADEVIEWERLOG = ns.OpenOptions
end
