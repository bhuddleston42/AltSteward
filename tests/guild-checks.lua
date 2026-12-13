local A,V,n=TestAddon,TestAddon.View,0
local function check(ok,why) assert(ok,why);n=n+1 end
local member,name,rank=false,nil,nil
function IsInGuild() return member end
function GetGuildInfo(unit) assert(unit=="player");return name,rank,1,"Forever" end
Mock.event("ADDON_LOADED","AltSteward");Mock.event("PLAYER_LOGIN");Mock.event("PLAYER_ENTERING_WORLD")
C_Timer.After(1,function() member=true end)
Mock.drain()
local records=A.db.characters
local c=records[Mock.guid]
check(A.GuildInfo(c)=="unknown","transient login false")
local function update(event) Mock.event(event or "PLAYER_GUILD_UPDATE");Mock.drain() end
name,rank="Storm Watch","Officer";update()
check(c.guild.name==name and c.guild.rank==rank,"membership")
local key=A.GuildInfo(c)
local saved=c.guild
name=nil;update()
check(c.guild==saved,"missing name preserves observation")
member=false
local read=GetGuildInfo
GetGuildInfo=function() error("loading") end;update()
check(c.guild==saved,"failed read")
GetGuildInfo=read
member,name,rank=true,"Storm Watch","Veteran"
Mock.combat=true;update("GUILD_ROSTER_UPDATE")
check(c.guild==saved,"defer in combat")
Mock.combat=false;update("PLAYER_REGEN_ENABLED")
check(c.guild.rank==rank and c.guild.at>saved.at,"promotion")
check(#A.Query("roster","storm veteran")==1,"guild and rank search")
records["Player-1-old"]={name="Old"}
records["Player-1-free"]={name="Free",guild={at=Mock.now,member=false}}
records["Player-1-same"]={name="Same",guild={at=Mock.now,name=name,realm="Forever"}}
records["Player-1-other"]={name="Other",guild={at=Mock.now,name=name,realm="Other"}}
for _,record in pairs(records) do record.faction="Alliance" end
local options={}
MenuUtil={CreateContextMenu=function(_,build)
    options={}
    build(nil,{CreateRadio=function(_,label,checked,pick) options[label]={pick=pick,checked=checked} end})
end}
local function click(b) b.scripts.OnClick(b) end
V:Open();Mock.drain();click(V.guildButton)
check(options["All guilds"].checked() and #V.rows==5,"initial roster")
check(options["Storm Watch · Forever"] and options["Storm Watch · Other"],"distinct realms")
options["Storm Watch · Forever"].pick()
check(V.guild==key and #V.rows==2,"same guild")
check(V.pool[1].title:GetText():find("|cffb8b8b8<Storm Watch>|r",1,true),"row label")
click(V.pool[1])
check(V.stats[1].value:GetText()=="Storm Watch · Veteran" and V.stats[1].label:GetText():find("ago"),"dated rank")
options.Unguilded.pick()
check(#V.rows==1 and V.rows[1].title=="Free" and not V.detail,"only confirmed unguilded")
options["Guild not recorded"].pick()
check(#V.rows==1 and V.rows[1].title=="Old","older records")
click(V.tabs.items);check(not V.guildButton:IsShown() and V.locationButton:IsShown(),"inventory independent")
click(V.tabs.roster);click(V.guildButton)
options["Storm Watch · Other"].pick()
A.SetCharacterHidden("Player-1-other",true)
check(V.guild=="all" and #V.rows==4 and V.restoreCharacter:IsShown(),"hidden guild cleared")
local picked
DaylightUI={API={major=1,minor=22,Menu=function(_,keys,labels,selected,pick)
    check(labels[key]=="Storm Watch" and selected=="all","Daylight options")
    picked=pick
end}}
click(V.guildButton);DaylightUI=nil;picked(key)
check(#V.rows==2,"Daylight selection")
member,name,rank=false,nil,nil;update()
check(A.GuildInfo(c)=="unguilded" and not c.guild.rank and #V.rows==1,"leave clears rank and refreshes")
member,name,rank=true,"New Guild","Recruit";update()
check(#A.Query("roster","recruit")==1 and #A.Query("roster","veteran")==0,"new guild membership")
print(n.." guild checks passed")
