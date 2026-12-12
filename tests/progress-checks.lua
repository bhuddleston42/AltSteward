local A,V,n=TestAddon,TestAddon.View,0
local function check(ok,why) assert(ok,why);n=n+1 end
local function event(name) Mock.event(name);Mock.drain() end
local x,y=.42,.57
local entries={{isHeader=true},{questID=91921,title="Return to Quinn",level=14},{questID=425,title="Ivar the Foul",level=15}}
local total,broken=2,false
function GetSubZoneText()return "Trade District" end
C_Map={GetBestMapForUnit=function(unit) assert(unit=="player");return 1453 end,
    GetPlayerMapPosition=function(id,unit) assert(id==1453 and unit=="player");return {GetXY=function()return x,y end} end}
C_QuestLog={GetNumQuestLogEntries=function()return #entries,total end,
    GetInfo=function(i) if not broken then return entries[i] end end,
    IsComplete=function(id)return id==91921 end,
    GetQuestObjectives=function(id)return {{text="Quest objective "..id,numFulfilled=1,numRequired=3,finished=id==91921}} end}
local rxpStep=49
RXP={GetGuideProgress=function()return rxpStep,1200 end,currentGuide={name="Silverpine",key="Horde|Silverpine",steps={
    [49]={stepId=1200,elements={{questId=91921},{questId=91921}}},[50]={stepId=1209,elements={{questId=425}}},
}}}
ZygorGuidesViewer={CurrentGuide={title="LEVELING\\Durotar",title_short="Durotar"},CurrentStepNum=15,
    CurrentStep={goals={{questid=42}}}}

Mock.event("ADDON_LOADED","AltSteward");Mock.event("PLAYER_LOGIN");event("PLAYER_ENTERING_WORLD")
local c=A.db.characters[Mock.guid]
check(c.location.zone=="Stormwind" and c.location.subzone=="Trade District" and c.location.mapID==1453,"player map location")
check(c.location.x==.42 and c.location.y==.57 and c.location.at>0,"normalized coordinates and age")
check(c.money==12050 and c.moneyAt>0,"gold and independent age")
check(#c.quests.items==2 and c.quests.items[1].complete and not c.quests.items[2].complete,"quest log and completion")
check(c.quests.items[2].objectives[1].fulfilled==1,"quest objective counts")
check(c.guides.rxp.step==49 and c.guides.rxp.stepID==1200 and #c.guides.rxp.questIDs==1,"RXP processed step and IDs")
check(c.guides.zygor.step==15 and c.guides.zygor.questIDs[1]==42 and not c.guides.primary,"Zygor coexists without guessed primary")
local function click(b)b.scripts.OnClick(b)end
V:Open();click(V.tabs.progress)
check(#V.rows==5,"visible progress tab")
V.query="Ivar";V:Refresh();click(V.pool[1])
check(#V.rows==1 and V.stats[4].value:GetText():find("Quest objective 425"),"filtered quest detail")
V.query="RestedXP";V:Refresh();click(V.pool[1])
check(V.stats[2].value:GetText()=="49","guide step detail")
V.query="Trade District";V:Refresh();click(V.pool[1])
check(V.stats[3].value:GetText()=="42.0, 57.0","location detail")

local previous=c.quests
broken=true;event("QUEST_LOG_UPDATE")
check(c.quests==previous,"unreadable log preserves complete observation")
broken=false;total=3;event("QUEST_LOG_UPDATE")
check(c.quests==previous,"collapsed log does not replace complete observation")
total=2;Mock.combat=true;event("QUEST_LOG_UPDATE")
check(c.quests==previous,"combat defers journal capture")
Mock.combat=false;event("PLAYER_REGEN_ENABLED")
check(c.quests~=previous and #c.quests.items==2,"quest capture catches up")
x,y=0,0;ZygorGuidesViewer=nil;event("ZONE_CHANGED")
check(not c.location.x and not c.location.y and not c.guides.zygor,"no fabricated position or unloaded guide")
entries,total={},0;event("QUEST_REMOVED")
check(#c.quests.items==0 and not c.quests.partial,"confirmed empty journal replaces old entry list")
rxpStep=50;Mock.money=99;Mock.event("PLAYER_LEAVING_WORLD")
check(c.guides.rxp.step==50 and c.guides.rxp.questIDs[1]==425 and c.money==99,"save exact guide cursor and cash at exit before debounce")
print(n.." progress capture and view checks passed")
