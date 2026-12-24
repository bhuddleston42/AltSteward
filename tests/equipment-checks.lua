local A=TestAddon
local n=0
local function check(condition,label) n=n+1; assert(condition,label) end
A.Init()
local guid="Player-1-mage"
local c={guid=guid,name="Example Mage",realm="Forever",faction="Alliance",class="MAGE",level=23}
A.db.characters[guid]=c
local db={}
local function define(id,loc,sub,stats,cid,lines)
    local v={id=id,link="item:"..id..":0:0",loc=loc,sub=sub,stats=stats,cid=cid or 4,name="Test "..id,level=1,lines=lines or {}}
    db[id]=v
    return v
end
local function item(ref)
    return db[tonumber(ref) or tonumber(tostring(ref):match("item:(%d+)"))]
end
local tips=0
C_TooltipInfo={GetHyperlink=function(link)
    tips=tips+1
    local t=item(link)
    if not t or t.loading then return end
    local lines={{leftText=t.name}}
    for _,s in ipairs(t.lines) do lines[#lines+1]={leftText=s} end
    return {lines=lines}
end}
C_Item={
    GetItemInfo=function(link)
        local t=item(link)
        if t then return t.name,t.link,2,20,t.level,"Armor","Type",1,t.loc,1,7,t.cid,t.sub end
    end,
    GetItemInfoInstant=function(link)
        local t=item(link)
        if t then return t.id,nil,nil,t.loc,nil,t.cid,t.sub end
    end,
    GetItemUniquenessByID=function(id)
        local t=db[id]
        if t then return t.unique or false,t.category and "Test category",t.category and 1,t.category end
    end,
    GetItemStats=function(link) return item(link).stats end
}
LOCALIZED_CLASS_NAMES_MALE={MAGE="Mage",WARRIOR="Warrior"}
local int,stam,str="ITEM_MOD_INTELLECT_SHORT","ITEM_MOD_STAMINA_SHORT","ITEM_MOD_STRENGTH_SHORT"
local function equipped(slot,v) return {slot=slot,id=v.id,link=v.link} end
local function setup(...)
    c.gear={at=10,complete=true,items={...},profile={trained={}}}
    c.bags={at=10,items={}};c.mail={at=10,items={}};c.bank={at=10,items={}}
    A.db.equipmentDeliveries=nil
end
local function offers(v,pool) return A.EquipmentUpgradeSlots(v.link,pool) end
local old=define(10,"INVTYPE_ROBE",1,{[int]=2})
local robe=define(11,"INVTYPE_CHEST",1,{[int]=4})
setup(equipped(5,old))
local u=offers(robe)[1]
check(u and u.slot==5 and u.guid==guid and u.itemLink==robe.link and u.previousLink==old.link and u.signature,"named occupied slot")
check(offers(robe)[1].signature==u.signature,"stable across rescans")
do
    local better=define(401,"INVTYPE_ROBE",1,{[int]=6})
    c.bags.items={{id=better.id,link=better.link}}
    check(#offers(robe)==0,"stronger wearable armor already in bags")
    better.level=40
    check(#offers(robe)==1,"unwearable armor does not fill slot")
    better.level=1
    better.loading=true
    check(#offers(robe)==1,"unknown carried stats do not imply superiority")
    better.loading=nil
    robe.lines={"Equip: Restore mana."}
    check(#offers(robe)==1,"carried comparison respects unique effects")
    robe.lines={}
    c.bags.items={}
    check(#offers(robe)==1,"bag alternatives recomputed per scan")
end
robe.stats={[int]=1,[stam]=7}
check(#offers(robe)==0,"withhold tradeoffs without a score")
robe.stats={[int]=4};c.gear.complete=nil
check(#offers(robe)==1,"legacy occupied slot")
local casterRing=define(12,"INVTYPE_FINGER",0,{[int]=5})
check(#offers(casterRing)==0,"legacy omissions are unknown")
c.gear.complete=true
local rings=offers(casterRing)
check(#rings==2 and rings[1].slot==11 and rings[2].slot==12,"both ring slots")
local unhelpful=define(13,"INVTYPE_FINGER",0,{[str]=5})
check(#offers(unhelpful)==0,"caster gets no strength-only ring")
local trinket=define(14,"INVTYPE_TRINKET",0,{},4,{"Use: Restore mana."})
check(#offers(trinket)==2,"usable effect trinket fills empty slot")
local inert=define(15,"INVTYPE_TABARD",0,{})
check(#offers(inert)==0,"cosmetic alone is not an upgrade")
local holdable=define(16,"INVTYPE_HOLDABLE",0,{[int]=2})
check(offers(holdable)[1].slot==17,"off hand")
local wand=define(17,"INVTYPE_RANGEDRIGHT",19,{},2,{"(8.0 damage per second)"})
check(#offers(wand)==0,"unlearned weapons")
c.gear.profile.trained[5009]=true
check(offers(wand)[1].slot==18,"learned ranged proficiency with client DPS line")
local staff=define(18,"INVTYPE_2HWEAPON",10,{},2,{"(9.0 damage per second)"})
local stronger=define(19,"INVTYPE_2HWEAPON",10,{[stam]=1},2,{"(10.0 damage per second)"})
setup(equipped(16,staff))
check(#offers(holdable)==0,"2H blocks offhand")
check(offers(stronger)[1].blocksOffHand,"existing weapon proves training and 2H reserves both hands")
stronger.lines={"(8.0 damage per second)"}
check(#offers(stronger)==0,"one stamina cannot conceal a DPS loss")
stronger.lines={}
check(#offers(stronger)==0,"missing weapon DPS cannot claim a stat upgrade")
setup(equipped(5,old))
robe.level=25;check(#offers(robe)==0,"recipient level");robe.level=1
robe.lines={"Classes: Warrior"};check(#offers(robe)==0,"class-locked gear")
robe.lines={"Classes: Warrior, Mage"};check(#offers(robe)==1,"matching class in list")
robe.lines={"Requires Engineering (50)"};check(#offers(robe)==0,"unknown prerequisite")
robe.lines={}
robe.sub=4;check(#offers(robe)==0,"invalid armor proficiency");robe.sub=1
old.lines={"Equip: A special effect."};check(#offers(robe)==0,"preserve incumbent special effect")
robe.lines=old.lines;check(#offers(robe)==1,"same given effect retained");robe.lines={};old.lines={}
old.loading=true;check(#offers(robe)==0,"no suggestion on missing incumbent data");old.loading=nil
old.stats={[int]=2};robe.stats={[int]=1,[stam]=5}
PawnCommon={Scales={Fire={}}};PawnIsReady=function()return true end
PawnGetItemData=function(link)return item(link)end
PawnGetSingleValueFromItem=function(v,scale) assert(scale=="Fire"); return v==old and 10 or 15 end
c.gear.profile.scale="Fire"
u=offers(robe)[1]
check(u and u.reason:find("Pawn",1,true) and u.gain==.5,"recipient's recorded Pawn weights permit tradeoff")
PawnGetAllScalesEx=function()return {{Name="Fire",IsVisible=true}}end
check(A.CaptureEquipmentProfile().scale=="Fire","capture one explicitly visible recipient scale")
PawnGetAllScalesEx=function()return {{Name="Fire",IsVisible=true},{Name="Frost",IsVisible=true}}end
check(not A.CaptureEquipmentProfile().scale,"multiple visible scales ambiguous")
-- Poise is optional. Never select the alt's scale on the sender or combine
-- one provider's candidate with another provider's incumbent.
local sender,level=Mock.guid,Mock.level
local owner={class=c.class,scale="FIRE",second="FROST"}
local fire={key="FIRE",name="Fire"}
local weights={INTELLECT=.5,STAMINA=1}
local edits={STAMINA=1}
Poise={ready=true,version="test",class=c.class,char=owner,
    db={chars={[guid]=owner},weights={MAGE={FIRE=edits}}},
    Scales={Main=function()return fire end,Active=function()return fire end,
        Weights=function()return weights end,
        Score=function(self,info)
            local w=self:Weights()
            return (info.stats.INTELLECT or 0)*w.INTELLECT+(info.stats.STAMINA or 0)*w.STAMINA
        end},
    Stats={Get=function(_,link)
        local v=item(link)
        return {id=v.id,equipLoc=v.loc,stats={INTELLECT=v.stats[int],STAMINA=v.stats[stam]}}
    end}}
Mock.guid,Mock.level=guid,c.level
local captured=A.CaptureEquipmentProfile()
check(captured.poise and captured.poise.key=="FIRE","manual Poise main with second scale")
do
    local ct,tr,readTalents=C_ClassTalents,C_Traits,A.CaptureLearnedTalents
    owner.scale="auto"
    Poise.Lower=string.lower
    fire.match="fire"
    Poise.Scales.List=function()return {fire} end
    C_ClassTalents={GetActiveConfigID=function()return 10 end}
    local rows={{traitNodeGroupID=2,currencyInfos={{spent=7}}}}
    C_Traits={GetConfigInfo=function()return {treeIDs={11}} end,
        GetGroupDisplayInfoByTreeID=function()return {{groupID=1,displayName="Arcane"},
            {groupID=2,displayName="Fire"},{groupID=3,displayName="Frost"}} end,
        GetGroupCurrencyInfo=function()return rows end}
    local snapshot={configID=10,trees={{treeID=11,groupID=1,spent=0},
        {treeID=11,groupID=2,spent=7},{treeID=11,groupID=3,spent=0}}}
    A.CaptureLearnedTalents=function()return snapshot end
    local function auto()return A.CaptureEquipmentProfile().poise end
    check(auto() and auto().key=="FIRE","single populated branch verified by purchased ranks")
    snapshot.configID=9
    check(not auto(),"wrong configuration")
    snapshot.configID=10
    snapshot.trees[3].spent=1
    check(not auto(),"missing populated branch")
    snapshot.trees[3].spent=7
    rows[2]={traitNodeGroupID=3,currencyInfos={{spent=7}}}
    check(not auto(),"equally populated branches")
    snapshot=nil
    check(not auto(),"missing or staged talent data")
    C_ClassTalents,C_Traits,A.CaptureLearnedTalents=ct,tr,readTalents
    owner.scale="FIRE"
end
Mock.guid,Mock.level=sender,level
Poise.char={scale="FROST"}
weights.INTELLECT,weights.STAMINA=4,.1
c.gear.profile=captured
u=offers(robe)[1]
check(u and u.reason:find("Poise Fire",1,true) and Poise.char.scale=="FROST","recipient weights survive sender login")
edits.STAMINA=.1
check(#offers(robe)==0,"custom weights changed since capture")
edits.STAMINA=1
c.gear.profile.scale="Fire"
local get=Poise.Stats.Get
Poise.Stats.Get=function(self,link)if link~=old.link then return get(self,link)end end
check(#offers(robe)==0,"no zero or Pawn substitution for unavailable Poise incumbent")
Poise=nil
check(offers(robe)[1].reason:find("Pawn",1,true),"Pawn when Poise is absent")
c.gear.profile.scale=nil;robe.stats={[int]=4}
c.bags.items={{id=robe.id}}
check(#offers(robe)==0,"already carried by recipient")
c.bags.items={};casterRing.unique=true;casterRing.lines={"Unique"}
c.bank=nil;check(#offers(casterRing)==0,"unique overall requires ownership observations")
c.bank={at=10,items={}}
u=offers(casterRing)[1]
check(u and u.uniqueKey=="item:12","unique item can be recommended to an eligible recipient")
check(A.RecordEquipmentUpgradeDelivery(u) and A.RecordEquipmentUpgradeDelivery(u)
    and #A.db.equipmentDeliveries[guid]==1,"idempotent confirmed delivery")
check(#offers(casterRing)==0,"in-flight unique prevents second ring")
c.gear.items[2]=equipped(11,casterRing);A.ReconcileEquipmentDeliveries(c)
check(not A.db.equipmentDeliveries[guid] and #offers(casterRing)==0,"equipped unique item closes the reservation")
c.gear.items[2]=nil;casterRing.category=123;casterRing.lines={"Unique-Equipped: Example (1)"}
c.bank=nil
check(offers(casterRing)[1].uniqueKey=="category:123","recognized equipped category")
local other=define(20,"INVTYPE_TRINKET",0,{[stam]=7})
other.unique=true;other.category=123;c.gear.items[2]=equipped(13,other)
check(#offers(casterRing)==0,"other equipped slot shares a limit category")
c.gear.items[2]=nil
local oldRing=define(21,"INVTYPE_FINGER",0,{[int]=1})
oldRing.unique=true;oldRing.category=123
c.gear.items[2]=equipped(12,oldRing)
rings=offers(casterRing)
check(#rings==1 and rings[1].slot==12,"limit category can replace its own occupied slot")
c.gear.items[2]=nil
local main=define(22,"INVTYPE_WEAPONMAINHAND",7,{[str]=2},2,{"(5.0 damage per second)"})
local shield=define(23,"INVTYPE_SHIELD",6,{[stam]=5})
local two=define(24,"INVTYPE_2HWEAPON",8,{[str]=8},2,{"(12.0 damage per second)"})
local one=define(25,"INVTYPE_WEAPON",7,{[str]=4},2,{"(7.5 damage per second)"})
c.class="WARRIOR";setup(equipped(16,main),equipped(17,shield))
c.gear.profile.trained[202]=true;c.gear.profile.scale="Fire"
PawnGetSingleValueFromItem=function(v) return v==two and 14 or v==main and 9 or v==shield and 7 or 20 end
check(#offers(two)==0,"two-handed score must beat both hands combined")
PawnGetSingleValueFromItem=function(v) return v==two and 20 or v==main and 9 or v==shield and 7 or 20 end
check(offers(two)[1].blocksOffHand,"successful two-handed comparison reserves both hands")
c.gear.profile.scale=nil
local oneOffers=offers(one)
check(#oneOffers==1 and oneOffers[1].slot==16 and not oneOffers[1].blocksOffHand,
    "usable one-handed weapon with better DPS and stats, no assumed dual wield")
c.class="MAGE";setup(equipped(5,old))
local cache=A.EquipmentUpgradeRecipients()
tips=0;offers(robe,cache);local initial=tips;offers(robe,cache)
check(initial>=2 and tips==initial,"cache exact links for one scan")
c.faction="Horde";check(#offers(robe)==0,"cannot mail across factions")
print(n.." equipment upgrade checks passed")
