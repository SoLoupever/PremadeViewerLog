local _, ns = ...

-- Blizzard only shows its "browse groups" button to the leader of a listed group.
-- This shows the same button to the other members, and the way back. It has to be
-- Blizzard's own button: the game blocks a search started by an addon's copy.

local function IsListedMember()
	return C_LFGList.HasActiveEntryInfo() and not UnitIsGroupLeader("player", LE_PARTY_CATEGORY_HOME)
end

function ns.InitBrowse()
	local viewer = LFGListFrame.ApplicationViewer

	local function Update()
		if IsListedMember() then
			viewer.BrowseGroupsButton:Show()
		end
	end
	viewer:HookScript("OnShow", Update)
	hooksecurefunc("LFGListApplicationViewer_UpdateInfo", Update)
	Update()

	hooksecurefunc("LFGListSearchPanel_UpdateButtonStatus", function(searchPanel)
		if IsListedMember() then
			searchPanel.BackButton:Hide()
			searchPanel.BackToGroupButton:Show()
		end
	end)
end
