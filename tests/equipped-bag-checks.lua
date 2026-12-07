local A, count = TestAddon, 0
local function check(condition, message)
    count = count + 1
    assert(condition, message)
end
local originalGearID = GetInventoryItemID
local sizes = {[0]=16, 8, 0, 14, 4}
local bagIDs = {[1]=777, [3]=888, [4]=999}
Constants={InventoryConstants={NumBagSlots=3,NumReagentBagSlots=1}}
NUM_BAG_SLOTS=3
Enum.GameRule={PvPRuleset=1,RPRuleset=2,HardcoreRuleset=3}
C_GameRules={IsGameRuleActive=function()return false end}
GetRealmName=function()return "" end
Mock.guid="Player-6794-main"
C_Container.ContainerIDToInventoryID=function(bag)return 19+bag end
C_Container.GetContainerNumSlots=function(id)return sizes[id] or 0 end
C_Container.GetContainerNumFreeSlots=function(id)return 0,id==3 and 32 or 0 end
GetInventoryItemID=function(unit,slot)
    if slot>=20 and slot<=23 then return bagIDs[slot-19] end
    return originalGearID(unit,slot)
end
GetInventoryItemLink=function(_,slot)
    local id=bagIDs[slot-19]
    if id then return "item:"..id end
end
Mock.event("ADDON_LOADED","AltSteward");Mock.event("PLAYER_LOGIN")
Mock.event("PLAYER_ENTERING_WORLD");Mock.drain()
local main=A.db.characters[Mock.guid]
local snapshot=main.equippedBags
check(main.ruleset=="PvE","record the Forever ruleset despite the empty realm name")
check(snapshot and #snapshot.slots==5,"record the backpack, regular slots and dedicated slot")
check(snapshot.slots[1].slot==0 and snapshot.slots[1].size==16 and not snapshot.slots[1].general,"permanent backpack")
check(snapshot.slots[2].id==777 and snapshot.slots[2].link=="item:777" and snapshot.slots[2].general,"identity and capacity for general bags")
check(snapshot.slots[3].size==0 and not snapshot.slots[3].id and snapshot.slots[3].general,"explicit empty general slot")
check(snapshot.slots[4].specialty and not snapshot.slots[4].general,"specialty bag in an ordinary bag slot")
check(snapshot.slots[5].specialty and not snapshot.slots[5].general,"dedicated profession slot, even with family zero")

bagIDs[1]=nil
Mock.event("PLAYER_EQUIPMENT_CHANGED");Mock.drain()
check(main.equippedBags==snapshot,"unresolved equipped bag keeps the last reliable snapshot")
bagIDs[1],sizes[1]=111,12
Mock.event("PLAYER_EQUIPMENT_CHANGED");Mock.drain()
check(main.equippedBags.slots[2].id==111 and main.equippedBags.slots[2].size==12,"equipping an upgrade refreshes its slot")
check(#A.BagUpgradeSlots()==0,"exclude current character")

local function alt(guid,name,faction,ruleset)
    A.db.characters[guid]={name=name, faction=faction or "Alliance", level=15, realm="", ruleset=ruleset, equippedBags=snapshot}
end
alt("Player-6794-near","Example Near")
alt("Player-6923-far","Example Far",nil,"PvE")
alt("Player-6794-ally","Example Ally",nil,"PvE")
alt("Player-6794-hostile","Example Hostile","Horde")
alt("Player-6794-pvp","Example PvP",nil,"PvP")
alt("Player-6923-unconfirmed","Example Unknown")
local slots=A.BagUpgradeSlots()
check(#slots==4,"only two compatible alts, two replaceable bag slots apiece")
check(slots[1].name=="Example Ally" and slots[1].size==0 and slots[1].slot==2 and slots[2].name=="Example Near","sort by upgrade gain then name")
check(slots[3].size==8 and slots[3].level==15 and slots[3].at==snapshot.at,"candidate carries level, date and size")
slots[1].size=40
check(A.BagUpgradeSlots()[1].size==0,"caller receives independent result records")

local legacy="Player-6794-old"
alt(legacy,"Example Legacy")
A.db.characters[legacy].equippedBags=nil
local daylight={time=Mock.now+20,bags={{section="bags",size=16},{section="bags",size=6},{section="bags",size=24,family=32},{section="profession",size=4},{section="keyring",size=16}}}
DaylightUIDB={characters={Old={guid=legacy,ruleset="PvE",inventory=daylight}}}
local legacyRows=A.Query("bags","",legacy)
check(#legacyRows==3 and #A.Query("bags","Backpack",legacy)==0,"legacy view excludes the permanent backpack and keyring")
check(legacyRows[1].title=="General bag" and legacyRows[1].sub:find("6 slots",1,true),"legacy saved size without inventing names")
check(legacyRows[2].title=="Specialty bag" and legacyRows[3].title=="Specialty bag","legacy specialty and dedicated bags")
slots=A.BagUpgradeSlots()
local n=0
for _,slot in ipairs(slots) do if slot.guid==legacy then n=n+1;check(slot.size==6 and slot.name=="Example Legacy","legacy saved general bag only") end end
check(n==1,"never infer omitted empty slots in Daylight records")
local currentRows=A.Query("bags","",Mock.guid)
check(#currentRows==4 and currentRows[1].title=="Material item:111" and currentRows[2].title=="Empty bag slot","native names and empty-slot labels")
check(#A.Query("bags","12 slots",Mock.guid)==1,"bag capacity search")
check(A.RowKey(currentRows[2])~=A.RowKey(currentRows[1]),"slot-stable distinct row keys")
local after={at=snapshot.at,slots=snapshot.slots}
local newer={time=snapshot.at+1,bags={{section="bags",size=16},{section="bags",size=8},{section="bags",size=14,family=32},{section="profession",size=4}}}
check(A.EquippedBags({equippedBags=after,daylightInventory=newer})==after,"matching later Daylight layout keeps native bag names and witnessed empty slots")
newer.bags[2].size=10
check(A.EquippedBags({equippedBags=after,daylightInventory=newer}).slots[2].size==10,"newer changed layout supersedes stale native capacity")
SlashCmdList.ALTSTEWARD("bags")
A.View:SelectCharacter(Mock.guid)
check(A.View.tab=="bags" and A.View.rows[2].title=="Empty bag slot","slash command, tab and character filter")
check(A.View.pool[1].icon.texture==134400 and A.View.pool[2].icon.texture:find("Slot-Bag",1,true),"native bag icon and empty-slot artwork")
A.View:Details(A.View.rows[1])
check(A.View.stats[2].value:GetText()=="12 slots","visible detail capacity")
A.db.characters[legacy].class="MAGE"
A.View:SelectCharacter(legacy)
check(A.View.pool[1].icon.texture:find("CHARACTERCREATE-CLASSES",1,true),"sizes-only records use the owner's class icon")

alt("Player-6794-namesake", "EXAMPLE ALLY")
local function available(guid,slot)
    for _,bag in ipairs(A.BagUpgradeSlots()) do if bag.guid==guid and bag.slot==slot then return true end end
    return false
end
check(not available("Player-6794-ally",2) and not available("Player-6794-namesake",2),"ambiguous recipient excluded case-insensitively")
check(not available("Player-6923-far",1),"equal ruleset alone does not establish mail realm")
local sent={guid="Player-6794-near",name="Example Near",slot=2,size=0,capacity=12,at=snapshot.at}
check(A.RecordBagUpgradeDelivery(sent),"accept confirmed delivery")
check(A.RecordBagUpgradeDelivery(sent) and #A.db.bagUpgradeDeliveries[sent.guid]==1,"duplicate success is idempotent")
check(not available(sent.guid,2) and available(sent.guid,1),"slot covered, other slot still available")
Mock.guid="Player-6794-another"
check(not available(sent.guid,2),"other senders see pending delivery")
local received=A.db.characters[sent.guid]
received.guid=sent.guid
received.equippedBags={at=Mock.now+60,slots={{slot=0,size=16},{slot=1,size=8,general=true},{slot=2,size=0,general=true}}}
A.ReconcileBagDeliveries(received)
check(not available(sent.guid,2),"logging in before collecting the letter preserves the reservation")
received.equippedBags.slots[3].size=12
A.ReconcileBagDeliveries(received)
check(A.db.bagUpgradeDeliveries[sent.guid]==nil and available(sent.guid,2),"observed equipped upgrade releases slot for future larger bags")
check(not A.RecordBagUpgradeDelivery({}),"reject incomplete completion messages")
local old={guid=legacy,name="Example Legacy",slot=1,size=6,at=daylight.time,capacity=10}
check(A.RecordBagUpgradeDelivery(old) and not available(legacy,1),"legacy capacity-only slot reserved after success")
local legacyCharacter=A.db.characters[legacy]
legacyCharacter.guid=legacy
legacyCharacter.equippedBags={at=daylight.time+1,slots={{slot=0,size=16},{slot=1,size=0,general=true},{slot=2,size=6,general=true}}}
A.ReconcileBagDeliveries(legacyCharacter)
check(available(legacy,1) and not available(legacy,2),"resolve compacted legacy index when the native layout arrives")
Mock.now=Mock.now+30*86400+1
check(available(legacy,2),"uncollected delivery expires after thirty days")
print(count.." equipped bag checks passed")
