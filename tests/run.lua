local root=arg[1] or '.'
assert(loadfile(root..'/tests/mock.lua'))()
if arg[2]=='abilities' then assert(loadfile(root..'/tests/ability-checks.lua'))() end
for _,file in ipairs({'Model.lua','Equipment.lua','Spells.lua','Talents.lua','Progress.lua','Gold.lua','Capture.lua','Counts.lua','View.lua','Core.lua'})do assert(loadfile(root..'/'..file))('AltSteward',TestAddon)end
if arg[2]=='gold' then return assert(loadfile(root..'/tests/gold-checks.lua'))() end
if arg[2]=='progress' then return assert(loadfile(root..'/tests/progress-checks.lua'))() end
if arg[2]=='factions' then return assert(loadfile(root..'/tests/faction-checks.lua'))() end
if arg[2]=='guild' then return assert(loadfile(root..'/tests/guild-checks.lua'))() end
if arg[2]=='counts' then return assert(loadfile(root..'/tests/count-checks.lua'))() end
if arg[2]=='abilities' then CheckLearnedAbilities();print(AbilityChecks..' learned ability checks passed')
elseif arg[2]=='bags' then assert(loadfile(root..'/tests/equipped-bag-checks.lua'))()
elseif arg[2]=='equipment' then assert(loadfile(root..'/tests/equipment-checks.lua'))()
else assert(loadfile(root..'/tests/checks.lua'))();print(Checks..' Alt Steward checks passed')end
