local A,V=TestAddon,TestAddon.View
local checks=0
local function check(ok,label) assert(ok,label);checks=checks+1 end
local broker
LibStub=function(name)
    if name=="LibDataBroker-1.1" then return {NewDataObject=function(_,_,obj)broker=obj end} end
end
Mock.event("ADDON_LOADED","AltSteward");Mock.event("PLAYER_LOGIN");Mock.event("PLAYER_ENTERING_WORLD");Mock.drain()
local player=Mock.guid
local other="Player-test-horde"
local c={name="Scout",faction="Horde",money=50000,realm="Forever",
    bags={at=Mock.now,items={{id=22,count=3}}},
    equippedBags={at=Mock.now,slots={{slot=1,size=6,general=true}}},
    skills={{name="First Aid",rank=10,maximum=75}},
    spells={items={{id=3,name="Fire",line="Test"}}},
    talents={trees={{name="Test",talents={{name="Focus",rank=1,maxRank=5}}}}},
    reputation={items={{name="Watch",standing="Friendly"}}},
    lockouts={items={{name="Cavern",resetAt=Mock.now+1000}}},
    guild={at=Mock.now,name="Scout guild",realm="Forever"}}
A.db.characters[other]=c
A.db.characters["Player-test-unknown"]={name="Older record"}
local faction="Alliance"
UnitFactionGroup=function() return faction end
V:Open()
local function toggle(on)
    V.bothFactions:SetChecked(on);V.bothFactions.scripts.OnClick(V.bothFactions)
    check(V.bothFactions:GetChecked()==on and A.BothFactions()==on,"saved checkbox agrees with displayed state")
end
local tabs={"roster","progress","bags","items","recipes","spells","talents","reputation","lockouts"}
local function checkTabs(include)
    for _,tab in ipairs(tabs) do
        local rows=A.Query(tab,"Scout")
        check((#rows>0)==include,tab.." search observes faction scope")
    end
end
check(not V.bothFactions:GetChecked() and #V.characters==1 and #A.Characters()==3,"default scope and full integration roster")
checkTabs(false)
toggle(true);checkTabs(true)
check(#V.characters==3 and V.summary:GetText():find(A.Money(Mock.money+50000),1,true),"opted-in list and gold include other faction")
check(#A.MailRecipients()==0,"browsing both factions does not authorize an opposing recipient")
A.Init();check(A.BothFactions(),"saved opt-in survives reinitialization")
V:SelectCharacter(other)
V.guild=A.GuildInfo(c);V:Refresh();V:Details(V.rows[1])
toggle(false)
check(not V.character and not V.detail and V.guild=="all" and #V.rows==1,"narrower scope clears opposing character, guild and details")
check(V.summary:GetText():find(A.Money(Mock.money),1,true),"gold narrows with scope")
A.db.hiddenCharacters[other]="Scout"
V:Refresh();check(not V.restoreCharacter:IsShown(),"restore picker excludes hidden opposite faction")
toggle(true);check(V.restoreCharacter:IsShown() and V.hidden[other],"restore picker can include both factions")
A.db.hiddenCharacters[other]=nil
Mock.guid=other;faction="Horde";V:Refresh()
check(not V.bothFactions:GetChecked() and #V.characters==1 and V.characters[1].guid==other,"Horde login starts on its own faction")
faction=nil;V:Refresh()
check(#V.characters==1 and V.characters[1].guid==other,"known player identity still scopes an unavailable live faction")
c.faction=nil;V:Refresh()
check(#V.characters==1 and V.characters[1].guid==other,"unknown faction cannot match unrelated unknown records")
Mock.guid=player;faction="Alliance";V:Refresh()
check(V.bothFactions:GetChecked(),"returning character retains its own opt-in")
toggle(false);checkTabs(false)
-- Forever returns an empty realm name even after character data loads.
GetRealmName=function()return "" end
A.CurrentRuleset=function()return "PvE" end
local function record(side,rules)
    return {name="Example",realm="",faction=side,ruleset=rules,money=10000}
end
A.db.characters={
    [player]=record("Alliance","PvE"),
    ["Player-1-legacy"]=record("Alliance",nil),
    ["Player-1-hidden"]=record("Alliance","PvE"),
    ["Player-1-other"]=record("Horde","PvE"),
    ["Player-1-pvp"]=record("Alliance","PvP"),
    ["Player-2-elsewhere"]=record("Alliance","PvE"),
    ["Player-unknown-id"]=record("Alliance","PvE")
}
A.db.hiddenCharacters["Player-1-hidden"]="Example"
local function hover(hasTitle)
    local tip={rows={},NumLines=function() return hasTitle and 1 or 0 end,
        AddLine=function(self,s)self[s]=true end,AddDoubleLine=function(self,k,v,...)
            self[k]=v
            table.insert(self.rows,{k,v,...})
        end}
    broker.OnTooltipShow(tip)
    return tip
end
local tip=hover()
check(tip["Your faction · PvE"]=="2 characters","empty realm uses GUID, excludes other realms, rulesets and hidden alts")
check(tip["Last known gold"]==A.Money(20000),"only matching gold included")
A.db.options.bothFactions[player]=true
check(hover()["Both factions · PvE"]=="3 characters","both factions stays within the realm")
GetRealmName=function()return nil end
A.CurrentRuleset=function()return nil end
A.db.characters["Player-1-pvp"]=nil
check(hover()["Both factions"]=="3 characters","no blank separator when no name or ruleset")
Mock.guid=nil
check(hover()["Waiting for character information."],"no false zero while character is loading")
Mock.guid=player
RAID_CLASS_COLORS={MAGE={r=.2,g=.8,b=1}}
local roster={}
A.VisibleCharacters=function() return roster end
for i=1,6 do
    roster[i]={guid="Player-1-"..i,name="Alt"..i,class=i==1 and "MAGE" or nil,
        level=i==1 and 1 or 23,observedAt=20-i,money=10000,zone="Zone"..i}
end
tip=hover(true)
check(not tip["Alt Steward"] and tip.Character=="Zone","honor host title and label columns")
check(tip.rows[4][1]:match("^Alt1 ") and tip.rows[4][1]:find("(1)",1,true) and tip.rows[4][3]==.2,"name first with class color and trailing level")
check(tip.rows[9][1]:match("^Alt6 ") and tip.rows[9][2]=="Zone6" and tip.rows[9][3]==1,"six visible rows even without class data")
check(tip["Left-click"]=="Close Alt Steward","compact action follows window state")
V.window:Hide()
for i=7,9 do roster[i]={guid="Player-1-"..i,name="Alt"..i,observedAt=20-i,money=10000} end
tip=hover()
check(tip["1 more character"] and tip["Last known gold"]==A.Money(90000) and tip.rows[11][2]=="Unknown zone","bounded recent list with total across roster")
check(tip["Left-click"]=="Open Alt Steward","open hint when hidden")
local simple={}
broker.OnTooltipShow({AddLine=function(_,s)simple[s]=true end})
check(simple["Click to open Alt Steward"],"single-column fallback")
print(checks.." faction filter checks passed")
