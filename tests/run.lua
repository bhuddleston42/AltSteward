local root=arg[1] or '.'
assert(loadfile(root..'/tests/mock.lua'))()
if arg[2]=='abilities' then assert(loadfile(root..'/tests/ability-checks.lua'))() end
for _,file in ipairs({'Model.lua','Spells.lua','Talents.lua','Capture.lua','View.lua','Core.lua'})do assert(loadfile(root..'/'..file))('AltSteward',TestAddon)end
if arg[2]=='abilities' then CheckLearnedAbilities();print(AbilityChecks..' learned ability checks passed')else assert(loadfile(root..'/tests/checks.lua'))();print(Checks..' Alt Steward checks passed')end
