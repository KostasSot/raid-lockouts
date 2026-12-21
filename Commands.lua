-- Commands: slash commands.
--   /lockouts, /rlo         open / close the lockout window
--   /lockouts options       options panel
--   /lockouts minimap       show/hide the minimap button
--   /lockouts version       your version / update instructions
--   /lockouts debug         diagnostics dump (see Modules\Debug.lua)
--   /lockouts testupdate    simulate "new version available" (this session only)

local _, ns = ...

SLASH_RAIDLOCKOUTS1 = "/lockouts"
SLASH_RAIDLOCKOUTS2 = "/rlo"

SlashCmdList["RAIDLOCKOUTS"] = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "options" or msg == "config" then
        ns.Options.Open()
    elseif msg == "minimap" then
        ns.MinimapButton.Toggle()
    elseif msg == "version" then
        ns.UpdatePopup.Show()
    elseif msg == "debug" then
        ns.Debug.Run()
    elseif msg == "testupdate" then
        ns.VersionCheck.Simulate()
    elseif msg == "help" then
        ns.Print("/lockouts - window, /lockouts options, /lockouts minimap, /lockouts version, /lockouts debug")
    else
        ns.Grid.TogglePinned()
    end
end
