-- Native spellbook and committed trait fixtures. No planner data or open spellbook
-- is required; the production addon is loaded by check.cjs after these APIs exist.
local book, traits = {}, {}
local bookType = { Spell=1, FutureSpell=2, PetAction=3, Flyout=4 }
Enum.SpellBookItemType = bookType
Enum.SpellBookSpellBank = { Player=0, Pet=1 }
GENERAL = "General"
SPELLBOOK_GENERAL_TAB = "General"

local function spell(id, name, subName, itemType)
    return {itemType=itemType or bookType.Spell, spellID=id, name=name, subName=subName}
end
local slots = {
    spell(5019, "Shoot"),
    spell(133, "Fireball", "Rank 1"),
    spell(145, "Fireball", "Rank 3"),
    spell(143, "Fireball", "Rank 2"),
    spell(3140, "Fireball", "Rank 4", bookType.FutureSpell),
    {itemType=bookType.Flyout, actionID=991, name="Travel"},
    spell(5143, "Arcane Missiles", "Rank 1"),
    spell(1459, "Arcane Intellect", "Rang 1"),
    spell(10007, "Passive Training"),
    spell(133, "Fireball", "Rank 1"), -- a second slot for an already known ID
    spell(10008, "Inactive ability"),
    spell(10009, "Hidden ability"),
    spell(10010, "Confirmed hidden class ability"),
}
slots[9].isPassive = true
slots[10].isOffSpec = false
local lines = {
    {name="General", skillLineID=0, itemIndexOffset=0, numSpellBookItems=1},
    {name="Fire", skillLineID=8, itemIndexOffset=1, numSpellBookItems=5},
    {name="Arcane", skillLineID=237, itemIndexOffset=6, numSpellBookItems=4},
    {name="Inactive", skillLineID=9908, offSpecID=1, itemIndexOffset=10, numSpellBookItems=1},
    {name="Hidden", skillLineID=9909, shouldHide=true, itemIndexOffset=11, numSpellBookItems=2},
}
local names = {}
for _, cell in ipairs(slots) do if cell.spellID then names[cell.spellID]=cell.name end end
C_SpellBook = {
    GetNumSpellBookSkillLines=function()
        book.scanCount=(book.scanCount or 0)+1
        return book.starting and 0 or book.generalOnly and 1 or #lines
    end,
    GetSpellBookSkillLineInfo=function(line)
        if line ~= book.missingLine then return lines[line] end
    end,
    GetSpellBookItemInfo=function(slot, bank)
        assert(bank==Enum.SpellBookSpellBank.Player, "player book only")
        if slot == book.failingSlot then error("spellbook cache unavailable") end
        if slot == book.unavailable then return nil end
        return slots[slot]
    end,
    IsSpellBookItemLowRank=function(slot) return slot==2 or slot==4 end,
    GetSpellBookItemName=function(slot) return slots[slot].name, slots[slot].subName end,
    IsSpellKnown=function(id)
        if id==10009 or id==90145 or book.noLongerKnows==id then return false end
        for _, cell in ipairs(slots) do
            if (cell.actionID==id or cell.spellID==id) and cell.itemType==bookType.Spell then return true end
        end
        return false
    end,
}
C_Spell = {
    GetSpellName=function(id) return names[id] end,
    GetSpellInfo=function(id) if names[id] then return {name=names[id],spellID=id} end end,
    GetOverrideSpell=function(id) return slots[3].actionID==id and slots[3].spellID or id end,
    GetSpellSubtext=function(id)
        if id==5143 and book.useRankFallback then return "Rank 1" end
        for _, cell in ipairs(slots) do if cell.spellID==id then return cell.subName end end
    end,
}

local groups = {
    {groupID=11, displayName="Arcane", orderIndex=0},
    {groupID=12, displayName="Fire", orderIndex=1},
    {groupID=13, displayName="Frost", orderIndex=2},
}
local nodeIDs, nodes, entries, definitions = {}, {}, {}, {}
local function talent(id, groupID, rank, maxRank, spellID, name)
    local entryID=id+1000
    local definitionID=id+2000
    nodeIDs[#nodeIDs+1]=id
    nodes[id]={ID=id,groupIDs={groupID},entryIDs={entryID},ranksPurchased=rank,
        activeRank=rank,currentRank=rank,maxRanks=maxRank,activeEntry={entryID=entryID,rank=rank}}
    entries[entryID]={definitionID=definitionID}
    definitions[definitionID]={spellID=spellID}
    names[spellID]=name
end
talent(101,11,2,2,70101,"Wand Specialization")
talent(102,11,5,5,70102,"Improved Channeling")
talent(103,11,2,3,70103,"Arcane Resilience")
talent(104,12,0,5,70104,"Improved Fireball")
talent(105,13,0,3,70105,"Precision")
-- For a choice node the active entry is the second one. The first entry exists
-- and is valid for this class, so blindly taking entryIDs[1] gives a wrong name.
table.insert(nodes[103].entryIDs,1,1109)
entries[1109]={definitionID=2109}
definitions[2109]={overrideName="Unchosen Talent",spellID=70109}

C_SpecializationInfo = {
    GetActiveSpecGroup=function() return traits.group or 2 end,
    GetCombatConfigIDForSpecGroup=function(group)
        assert(group==2,"use active spec group")
        if not traits.unavailable then return 74 end
    end,
}
C_ClassTalents = {GetActiveConfigID=function() if not traits.unavailable then return 74 end end}
C_Traits = {
    GetConfigInfo=function(config)
        assert(config==74,"active class config")
        return {ID=74,treeIDs=traits.secondTree and {550,551} or {550}}
    end,
    ConfigHasStagedChanges=function() return traits.staged or false end,
    GetGroupDisplayInfoByTreeID=function(tree)
        if tree==551 then return {{groupID=21,displayName="Extra",orderIndex=0}} end
        assert(tree==550,"requested class tree")
        return groups
    end,
    GetTreeNodes=function(tree) return tree==551 and {106} or nodeIDs end,
    GetNodeInfo=function(_,id)
        if id==106 then return {ID=106,groupIDs={21},entryIDs={1106},ranksPurchased=1,
            activeRank=1,maxRanks=1,activeEntry={entryID=1106,rank=1}} end
        if id~=traits.missingNode then return nodes[id] end
    end,
    GetEntryInfo=function(_,id) return id==1106 and {definitionID=2106} or entries[id] end,
    GetDefinitionInfo=function(id) return id==2106 and {overrideName="Second Tree Talent"} or definitions[id] end,
    GetTreeCurrencyInfo=function() return {{quantity=0}} end,
}

AbilityChecks=0
local function check(ok, reason)
    AbilityChecks=AbilityChecks+1
    assert(ok,reason)
end
local function rank(node, value)
    node.ranksPurchased=value
    node.activeRank=value
    node.currentRank=value
    node.activeEntry.rank=value
end
local function spellsByID(snapshot)
    assert(snapshot and snapshot.items, "expected learned spell rows")
    local byID={}
    for _, row in ipairs(snapshot.items) do
        assert(not byID[row.id], "duplicate learned rank "..tostring(row.id))
        byID[row.id]=row
    end
    return byID
end
local function talentsByName(snapshot)
    assert(snapshot and snapshot.trees, "expected learned talent trees")
    local trees, byName={},{}
    for _, tree in ipairs(snapshot.trees) do
        trees[tree.name]=tree
        for _, row in ipairs(tree.talents) do byName[row.name]=row end
    end
    return trees, byName
end

function CheckLearnedAbilities()
    local A=TestAddon
    local spells=spellsByID(A.CaptureLearnedSpells())
    check(spells[133].rank==1 and spells[143].rank==2 and spells[145].rank==3,
        "distinct learned Fireball ranks survive native book order and low-rank hiding")
    check(spells[145].name=="Fireball" and spells[145].line=="Fire","spell and line names retained")
    check(spells[1459].rank==1 and spells[1459].rankText=="Rang 1","localized rank text and number")
    check(spells[10007].passive and not spells[10007].rank,"unranked learned passive")
    check(not spells[3140] and not spells[991],"future rank and flyout excluded")
    check(not spells[10008] and not spells[10009],"inactive and hidden spell lines excluded")
    check(spells[10010] and spells[10010].name=="Confirmed hidden class ability",
        "a hidden active class-line spell requires positive native knowledge")
    check(spells[5019] and spells[5019].line=="General","General tab retains the learned Shoot ability")
    slots[7].subName=nil
    book.useRankFallback=true
    check(spellsByID(A.CaptureLearnedSpells())[5143].rank==1,"rank lookup from spell ID when book omits its label")
    book.useRankFallback=false
    slots[7].subName="Rank 1"
    slots[3].actionID=145
    slots[3].spellID=90145
    slots[3].subName="Borrowed form"
    slots[3].name="Temporary fire spell"
    local getSubtext=C_Spell.GetSpellSubtext
    C_Spell.GetSpellSubtext=function(id) if id==145 then return "Rank 3" end;return getSubtext(id) end
    local base=spellsByID(A.CaptureLearnedSpells())
    check(not base[90145] and base[145] and base[145].name=="Fireball" and base[145].rank==3,
        "temporary spell override cannot replace the learned base rank")
    C_Spell.GetSpellSubtext=getSubtext
    slots[3].spellID=145
    slots[3].name="Fireball"
    slots[3].subName="Rank 3"
    slots[3].actionID=133
    slots[4].actionID=133
    local sharedID=spellsByID(A.CaptureLearnedSpells())
    check(sharedID[133].rank==1 and sharedID[143].rank==2 and sharedID[145].rank==3,
        "learned ranks with a shared action ID retain each individual learned spell ID")
    slots[3].actionID=nil
    slots[4].actionID=nil
    book.failingSlot=4
    check(A.CaptureLearnedSpells()==nil,"single native slot throwing invalidates incomplete book")
    book.failingSlot=nil
    book.missingLine=2
    check(A.CaptureLearnedSpells()==nil,"unavailable skill line invalidates book")
    book.missingLine=nil
    slots[3].isTemporary=true
    slots[4].isOffSpec=true
    local exclusions=spellsByID(A.CaptureLearnedSpells())
    check(not exclusions[145] and not exclusions[143] and exclusions[133],"temporary and inactive entries in class lines excluded")
    slots[3].isTemporary=nil
    slots[4].isOffSpec=nil
    book.generalOnly=true
    check(A.CaptureLearnedSpells()==nil,"early book containing General alone retains last good class snapshot")
    book.generalOnly=false
    local complete=A.CaptureLearnedSpells()
    lines[3].numSpellBookItems=2 -- drops Passive Training but leaves both primary schools available
    check(A.CaptureLearnedSpells(complete)==nil,"shortened native page cannot silently drop a still-known spell")
    book.noLongerKnows=10007
    local genuine=spellsByID(A.CaptureLearnedSpells(complete))
    check(genuine[145] and not genuine[10007],"spell explicitly lost on a new spec can leave the snapshot")
    book.noLongerKnows=nil
    lines[3].numSpellBookItems=4
    local snapshot=A.CaptureLearnedTalents()
    local trees, talents=talentsByName(snapshot)
    check(snapshot.configID==74 and snapshot.spent==9,"active configuration and committed points")
    check(trees.Arcane.spent==9 and trees.Fire.spent==0 and trees.Frost.spent==0,"three named talent branches")
    check(talents["Wand Specialization"].rank==2 and talents["Improved Channeling"].rank==5,"allocated ranks")
    local resilience=talents["Arcane Resilience"]
    check(resilience and resilience.rank==2 and resilience.maxRank==3 and resilience.entryID==1103
        and resilience.nodeID==103 and resilience.spellID==70103,"selected entry in a multi-entry node")
    check(not talents["Unchosen Talent"] and not talents.Precision,"unselected talents excluded")
    traits.secondTree=true
    local extra=A.CaptureLearnedTalents()
    local allTrees, allTalents=talentsByName(extra)
    check(extra.spent==10 and allTrees.Extra.spent==1 and allTalents["Second Tree Talent"],
        "additional active trait trees contribute their own ranks")
    traits.secondTree=false
    local previousEntry=nodes[103].activeEntry
    nodes[103].activeEntry=nil
    check(A.CaptureLearnedTalents()==nil,"unresolved choice cannot be attributed to first candidate")
    nodes[103].activeEntry=previousEntry

    local function fire(event)
        Mock.event(event)
        Mock.drain()
    end
    Mock.event("ADDON_LOADED","AltSteward")
    Mock.event("PLAYER_LOGIN")
    fire("PLAYER_ENTERING_WORLD")
    local c=A.db.characters[Mock.guid]
    check(c.spells and c.spells.at and c.talents and c.talents.at,"both saved on normal world entry")
    SlashCmdList.ALTSTEWARD("spells Fireball")
    check(A.View.tab=="spells" and #A.View.rows==3 and A.View.rows[1].spell.id==145,
        "spell command lists all learned matching ranks, highest first")
    A.View:Details(A.View.rows[1])
    check(A.View.detail.spell.rank==3,"spell detail belongs to selected rank")
    SlashCmdList.ALTSTEWARD("talents resilience")
    check(A.View.tab=="talents" and #A.View.rows==1 and A.View.rows[1].tree.name=="Arcane",
        "talent command finds learned ranks in their tree")
    A.View:Details(A.View.rows[1])
    check(A.View.detail.talent.rank==2 and A.View.detail.talent.maxRank==3,"talent detail links the committed rank")
    A.View:Toggle()
    local lastGood=c.spells
    local absent=table.remove(lines,3) -- a smaller but otherwise valid collection of native sections
    Mock.event("SPELLS_CHANGED")
    C_Timer.After(1,function()
        check(c.spells==lastGood and spellsByID(c.spells)[5143].rank==1,
            "briefly missing spell section cannot be committed while its spells are still known")
        table.insert(lines,3,absent)
    end)
    Mock.drain()
    check(c.spells.at>lastGood.at and spellsByID(c.spells)[5143].rank==1,
        "bounded retry saves the restored spell section with a fresh timestamp")
    slots[7].subName=""
    fire("SPELLS_CHANGED")
    local observed=spellsByID(c.spells)[5143]
    check(observed and observed.rank==1 and observed.rankText=="Rank 1",
        "unchanged learned ID keeps its last verified rank when both native labels are empty")
    slots[7].subName="Rank 1"
    traits.group=1
    absent.offSpecID=2
    fire("SPELLS_CHANGED")
    check(not spellsByID(c.spells)[5143] and spellsByID(c.spells)[145],
        "switching spec genuinely removes spells in an explicitly inactive section")
    traits.group=nil
    absent.offSpecID=nil
    fire("SPELLS_CHANGED")
    check(spellsByID(c.spells)[5143].rank==1,"reactivating the original spec records its spells again")
    local previousSpells, previousTalents=c.spells,c.talents
    book.unavailable=4
    traits.missingNode=102
    check(A.CaptureLearnedSpells()==nil,"incomplete book rejected")
    check(A.CaptureLearnedTalents()==nil,"partial trait data rejected")
    fire("TRAIT_CONFIG_UPDATED")
    check(c.talents==previousTalents and c.spells==previousSpells,"partial refresh preserves both last good reads")
    book.unavailable=nil
    traits.missingNode=nil
    traits.staged=true
    rank(nodes[103],3)
    fire("TRAIT_CONFIG_UPDATED")
    check(c.talents==previousTalents,"uncommitted talent changes preserve prior ranks and capture time")
    traits.staged=false
    fire("TRAIT_CONFIG_UPDATED")
    check(c.talents.spent==10 and c.talents.at>previousTalents.at,"committed change advances talent observation")
    slots[5].itemType=bookType.Spell
    Mock.combat=true
    fire("SPELLS_CHANGED")
    check(not spellsByID(c.spells)[3140],"combat defers spell refresh")
    Mock.combat=false
    fire("PLAYER_REGEN_ENABLED")
    check(spellsByID(c.spells)[3140].rank==4,"learning a rank updates the snapshot after combat")

    for _, node in pairs(nodes) do rank(node,0) end
    fire("PLAYER_TALENT_UPDATE")
    check(c.talents.spent==0 and #c.talents.trees==3,"confirmed full respec replaces old allocation")
    local _, resetTalents=talentsByName(c.talents)
    check(next(resetTalents)==nil,"no stale individual talents after respec")

    local originalGUID=Mock.guid
    fire("PLAYER_LEAVING_WORLD")
    Mock.guid="Player-1-other"
    book.starting=true
    traits.unavailable=true
    fire("PLAYER_ENTERING_WORLD")
    local other=A.db.characters[Mock.guid]
    check(not other.spells and not other.talents,"unobserved character remains unknown during cold login")
    check(A.db.characters[originalGUID]==c and spellsByID(c.spells)[3140].rank==4,
        "new character cannot replace another character's spellbook")
    book.starting=false
    traits.unavailable=false
    rank(nodes[101],1)
    SlashCmdList.ALTSTEWARD("refresh")
    Mock.drain()
    check(other.talents.spent==1 and c.talents.spent==0 and other.spells,"manual refresh uses current GUID")

    fire("PLAYER_LEAVING_WORLD")
    Mock.guid="Player-1-late"
    book.starting=true
    traits.unavailable=true
    local before=book.scanCount
    Mock.event("PLAYER_ENTERING_WORLD")
    C_Timer.After(1, function() book.starting=false;traits.unavailable=false end)
    Mock.drain()
    local late=A.db.characters[Mock.guid]
    check(late.talents.spent==1 and spellsByID(late.spells)[3140],"cold login self-recovers without a second event")
    check(book.scanCount==before+2,"initial failed scan has one bounded successful retry")
    slots[5].itemType=bookType.FutureSpell
    Mock.event("LEARNED_SPELL_IN_SKILL_LINE")
    Mock.event("PLAYER_LOGOUT")
    check(not spellsByID(late.spells)[3140],"last pending native change captured on immediate logout")
    local saved=late.spells
    Mock.drain()
    check(late.spells==saved,"queued post-logout timer cannot replace final observation")
end
