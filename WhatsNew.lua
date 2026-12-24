-- Generated from CHANGELOG.md by tools/release-notes.cjs --write.
local addon, ns = ...
local notes = {
    {"version", "0.12.1"},
    {"heading", "New"},
    {"item", "Open What's New in settings to read recent changes in game."},
    {"heading", "Fixed"},
    {"item", "Crafting and mail suggestions skip armor when the recipient already carries a better piece for that slot. This applies to slots that hold one item."},
    {"version", "0.12.0"},
    {"item", "Read your gold balance, session change and realm total at a glance, with class colors for your other characters."},
    {"item", "Select a recipe in Crafting to order the finished item from an alt through Mail Steward. You can also add a task to send materials from your bags."},
}
function ns.ShowWhatsNew()
    LibStub("StewardProfiles-1.0"):ShowNews(addon, "Alt Steward", notes)
end
