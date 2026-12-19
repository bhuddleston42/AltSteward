local A=TestAddon
Checks=0
local function check(ok,label)Checks=Checks+1;assert(ok,label)end
local function eq(a,b,label)check(a==b,(label or "equal")..": "..tostring(a).." ~= "..tostring(b))end
Mock.event("ADDON_LOADED","AltSteward");Mock.event("PLAYER_LOGIN");Mock.event("PLAYER_ENTERING_WORLD");Mock.drain()
local c=A.db.characters[Mock.guid]
eq(c.name,"Examplemage Kal","Forever full identity");eq(c.skills[1].rank,100,"actual rank");eq(#c.bags.items,1,"bags captured")
eq(#c.gear.items,1,"equipment captured");eq(c.bank,nil,"bank is unknown before visit");eq(c.mail,nil,"mail is unknown before visit")
eq(c.recipes,nil,"recipes unknown before opening");check(Mock.raidRequested,"request lockout freshness");eq(c.lockouts,nil,"wait for actual raid update")
Mock.event("UPDATE_INSTANCE_INFO");Mock.drain();eq(#c.lockouts.items,1,"raid response captured")
Mock.noLock=true;Mock.event("UPDATE_INSTANCE_INFO");Mock.drain();eq(#c.lockouts.items,0,"confirmed empty lockouts replace old ones")
local bags=c.bags;Mock.bagError=true;Mock.event("BAG_UPDATE_DELAYED");Mock.drain();eq(c.bags,bags,"failed bag read preserves snapshot");Mock.bagError=false
local skills=c.skills;Mock.profFail=true;Mock.event("SKILL_LINES_CHANGED");Mock.drain();eq(c.skills,skills,"failed skills preserve ranks");Mock.profFail=false
Mock.emptyGear=true;Mock.event("PLAYER_ENTERING_WORLD");Mock.drain();eq(#c.gear.items,1,"loading empty equipment preserves prior")
Mock.event("PLAYER_EQUIPMENT_CHANGED");Mock.drain();eq(#c.gear.items,0,"explicit unequip can clear equipment");Mock.emptyGear=false
Mock.event("BANKFRAME_OPENED");Mock.drain();eq(c.bank,nil,"open event alone not ready")
Mock.event("BAG_UPDATE_DELAYED");Mock.drain();eq(c.bank.items[1].id,200,"ready bank scan");eq(A.db.accountBank.items[1].id,200,"account bank scan")
local bank=c.bank;Mock.bankSlots=0;Mock.event("BAG_UPDATE_DELAYED");Mock.drain();eq(c.bank,bank,"unloaded bank tab cannot erase snapshot");Mock.bankSlots=2
Mock.event("BANKFRAME_CLOSED");Mock.event("BAG_UPDATE_DELAYED");Mock.drain();eq(c.bank,bank,"closed bank not rescanned")
Mock.event("MAIL_SHOW");Mock.drain();eq(c.mail,nil,"wait for inbox response")
Mock.event("MAIL_INBOX_UPDATE");Mock.drain();eq(c.mail.items[1].count,3,"mail attachment captured");eq(c.mail.money,20,"mail money recorded")
local mail=c.mail;Mock.mailTotal=2;Mock.event("MAIL_INBOX_UPDATE");Mock.drain();eq(c.mail,mail,"partial inbox retains prior")
Mock.mailTotal=1;Mock.mailQuantity=nil;Mock.event("MAIL_INBOX_UPDATE");Mock.drain();eq(c.mail,mail,"partial attachment retains prior")
Mock.mailQuantity=3;Mock.mailCount=0;Mock.mailTotal=0;Mock.event("MAIL_INBOX_UPDATE");Mock.drain();eq(#c.mail.items,0,"confirmed empty inbox replaces old mail")
Mock.event("TRADE_SKILL_SHOW");Mock.drain();eq(#c.recipes[197].items,2,"learned recipes only");eq(c.recipes[197].items[1].reagents[1].ids[1],400,"reagents stored")
local recipes=c.recipes[197];Mock.linked=true;Mock.event("TRADE_SKILL_LIST_UPDATE");Mock.drain();eq(c.recipes[197],recipes,"linked profession cannot overwrite learned recipes")
Mock.linked=false;Mock.recipeFail=true;Mock.event("TRADE_SKILL_LIST_UPDATE");Mock.drain();eq(c.recipes[197],recipes,"incomplete recipes preserve snapshot");Mock.recipeFail=false
local ids=Mock.recipeIDs;Mock.recipeIDs={};for i=1,60 do Mock.recipeIDs[i]=i end
A.Schedule("recipes")
local first=table.remove(Mock.timers,1);first.fn();check(#Mock.timers>0,"large recipe scan yields between batches")
Mock.event("TRADE_SKILL_CLOSE");Mock.drain();eq(c.recipes[197],recipes,"closing profession cancels incomplete batch")
Mock.recipeIDs=ids;Mock.event("TRADE_SKILL_SHOW");Mock.drain()
local oldLevel=c.level;Mock.level=0;Mock.event("PLAYER_LEVEL_UP");Mock.drain();eq(c.level,oldLevel,"unavailable zero level cannot erase captured level");Mock.level=20
Mock.combat=true;local money=c.money;Mock.money=99999;Mock.event("PLAYER_MONEY");Mock.event("BAG_UPDATE_DELAYED");Mock.drain();eq(c.money,money,"scans defer during combat")
Mock.combat=false;Mock.event("PLAYER_REGEN_ENABLED");Mock.drain();eq(c.money,99999,"deferred capture resumes")
c.gear.profile.poise={key="FIRE"}
Mock.event("PLAYER_LEAVING_WORLD");Mock.money=0;Mock.event("PLAYER_MONEY");Mock.drain();eq(c.money,99999,"teardown cannot erase gold")
eq(c.gear.profile.poise and c.gear.profile.poise.key,"FIRE","logout preserves verified scale when traits are unavailable")
Mock.event("PLAYER_ENTERING_WORLD");Mock.drain()
ForeverRosterDB={ [Mock.guid]={name="Examplemage Kal",level=21,observedAt=Mock.now+20,professions="Tailoring 110/150",professionsAt=Mock.now+20},
 ["Player-1-two"]={name="Baraela Kal",class="WARLOCK",level=5,faction="Horde",observedAt=Mock.now},restedStandard20261128={characters={}}}
DaylightUIDB={characters={one={guid=Mock.guid,inventory={time=Mock.now+40,money=42,bags={{items={[2]={"item:100:of-fire",7,134400,2}}}}}},
 wrong={guid="Player-unknown",inventory={time=Mock.now+50,bags={{items={{"item:666",2}}}}}}},accountBank={time=Mock.now+50,tabs={{items={{"item:900",2}}}}}}
ForeverRestedLedgerAPI={Rows=function()return{{guid=Mock.guid,balance="~50%",estimated=true}}end}
local roster=A.Characters();eq(#roster,2,"metadata ignored and same-looking names remain distinct")
local merged;for _,v in ipairs(roster)do if v.guid==Mock.guid then merged=v end end
eq(merged.level,21,"newer roster level wins");eq(merged.rest.balance,"~50%","existing rested provider reused")
eq(merged.skillsAt,c.skillsAt,"newer summary cannot falsify older detailed skill timestamp")
eq(A.Inventory(merged,"bags").items[1].count,7,"newer native snapshot wins");eq(A.Inventory(merged,"bags").items[1].link,"item:100:of-fire","suffix link preserved")
eq(c.bags.items[1].count,5,"read adapter never mutates our snapshot");eq(DaylightUIDB.characters.one.inventory.bags[1].items[2][2],7,"native saved data unchanged")
eq(#A.Query("roster","horde"),0,"opposing faction excluded by default")
A.SetBothFactions(true)
eq(#A.Query("roster","horde"),1,"opted-in faction search")
A.SetBothFactions(false)
eq(#A.Query("roster","Examplemage",Mock.guid),1,"character filter")
check(A.Match("[.*", "literal [.* token"),"search punctuation is literal")
eq(A.ItemName({id=100,link="item:100:of-frost"}),"Robe of Frost","item suffix name");eq(A.ItemName({id=100}),"Robe","ID and exact-link caches remain independent")
local all=A.Query("items","");local shared=0;for _,v in ipairs(all)do if v.place=="account bank"then shared=shared+1;eq(v.item.id,900,"newer shared snapshot")end end;eq(shared,1,"account bank counted once")
local selected=A.Query("items","",Mock.guid);for _,v in ipairs(selected)do check(v.place~="account bank","shared bank not attributed to one character")end
local crafting=A.Query("recipes","Tailoring",Mock.guid);eq(#crafting,3,"profession and learned recipes browsable")
ForeverRestedLedgerAPI.Rows=function()error("unavailable")end;eq(#A.Characters(),2,"optional provider failure isolated")
DaylightUI=nil;ForeverForge=nil;A.View:Toggle();check(A.View.window:IsShown(),"standalone window opens with no UI dependency")
for _,tab in ipairs({"roster","items","recipes","reputation","lockouts"})do A.View.tab=tab;A.View.detail=nil;A.View:Refresh();for _,row in ipairs(A.View.rows)do A.View:Details(row)end;check(true,"browse "..tab)end
A.View.tab="roster";A.View.character=Mock.guid;A.View:Refresh();A.View:Details(A.View.rows[1]);Mock.money=123456;Mock.event("PLAYER_MONEY");Mock.drain();eq(A.View.detail.character.money,123456,"selected detail refreshes after capture")
A.View.search:SetText("[.*");Mock.drain();eq(#A.View.rows,0,"search refresh works");A.View:Toggle();check(not A.View.window:IsShown(),"toggle closes read-only view")
local calls={}
DaylightUI={API={major=1,minor=22,
 Colors=function()return{TITLE={1,1,0},VALUE={1,1,1},TEXT={1,1,1},LABEL={.5,.5,.5}}end,
 Skin=function()calls.skin=(calls.skin or 0)+1 end,
 Text=function(parent)return parent:CreateFontString()end,
 Button=function(parent,label,height)local f=CreateFrame("Button",nil,parent);f:SetHeight(height);return f end,
 Tab=function(parent,label)local f=CreateFrame("Button",nil,parent);f.Pick=function(value)f.picked=value end;return f end,
 Input=function(parent,opts)local f=CreateFrame("EditBox",nil,parent);f:SetScript("OnTextChanged",function(b)opts.onChange(b:GetText())end);return f end,
 Close=function(parent,fn)local f=CreateFrame("Button",nil,parent);f:SetScript("OnClick",fn);return f end,
 On=function(event,fn)calls.style=fn end,
 ClassColor=function()return .2,.8,1 end}}
A.View.window=nil;A.View.labels={};A.View.pool={};A.View.detail=nil;A.View.query="";A.View:Toggle();Mock.drain()
check(calls.skin>0,"native Daylight skin API used");check(calls.style,"native style-change subscription")
calls.style();check(A.View.window:IsShown(),"style update preserves window visibility")
eq(A.View.filter.caption:GetText(),"Examplemage Kal","native custom buttons retain caption")

local stale="Player-1-two"
ForeverRosterDB[stale].faction="Alliance"
local v=A.View
v.tab="roster";v.query="";v:SelectCharacter(stale);v:Details(v.rows[1])
check(v.hideCharacter:IsShown() and #A.MailRecipients()==1,"offline character can be hidden")
local popup
StaticPopupDialogs={}
StaticPopup_Show=function(key,name,_,guid) popup={key=key,name=name,guid=guid} end
v.hideCharacter.scripts.OnClick()
check(popup.guid==stale and popup.name:find(ForeverRosterDB[stale].name,1,true) and #A.Characters()==2,"confirm exact identity before hiding")
StaticPopupDialogs[popup.key].OnAccept(nil,popup.guid)
A.Init()
eq(#A.Characters(),1,"import stays hidden across startup")
eq(#A.Query("roster","",stale),0,"hidden record excluded from search")
eq(#A.MailRecipients(),0,"hidden record excluded from upgrade recipients")
check(v.character==nil and v.detail==nil and v.restoreCharacter:IsShown(),"view clears hidden character and offers restore")
eq(A.Characters()[1].guid,Mock.guid,"similarly named character remains")
check(not A.SetCharacterHidden(Mock.guid,true),"current character protected")
local restored
DaylightUI.API.Menu=function(_,keys,labels,_,pick)
    check(#keys==1 and labels[stale]:find(ForeverRosterDB[stale].name,1,true),"restore menu identifies hidden record")
    restored=keys[1];pick(restored)
end
v.restoreCharacter.scripts.OnClick(v.restoreCharacter)
check(restored==stale and #A.Characters()==2 and #A.MailRecipients()==1 and not v.restoreCharacter:IsShown(),"restore re-enables the same identity")
