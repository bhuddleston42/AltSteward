local A,tip=TestAddon,GameTooltip
tip:Show()
local n,style,post,plugin,shift,refreshes=0,nil,nil,nil,false,0
local function check(ok,msg) n=n+1;assert(ok,msg) end
local function eq(a,b,msg) check(a==b,msg.." expected "..tostring(b)..", got "..tostring(a)) end
Enum.TooltipDataType={Item=2}
TooltipDataProcessor={AddTooltipPostCall=function(kind,fn) eq(kind,2,"item post call");post=fn end}
DaylightUI={API={major=1,TooltipStyle=function() return style end,For=function()
    return {AddTooltipLines=function(kind,fn) eq(kind,"item","Daylight item kind");plugin=fn;return {} end}
end}}
function IsShiftKeyDown() return shift end
function tip:HookScript(key,fn) self.scripts[key]=fn end
function tip:GetItem() return "Cloth","item:"..self.id end
function tip:RefreshDataNextUpdate() refreshes=refreshes+1 end
function tip:AddDoubleLine(left,right) self.rows[#self.rows+1]={left,right} end
function tip:AddLine(text) self.rows[#self.rows+1]={text} end
function tip:NumLines() return #self.rows end
local function clear(id)
    tip.id=id;tip.rows={};tip.pieces={}
    if tip.scripts.OnTooltipCleared then tip.scripts.OnTooltipCleared(tip) end
end
local function fill(id)
    clear(id)
    post(tip,{id=id});post(tip,{id=id})
    if style then
        eq(#tip.rows,0,"single renderer owns styled tooltip")
        local data={link="item:"..id,style=style}
        if Mock.runDaylight then
            Mock.runDaylight(plugin,tip,data);Mock.runDaylight(plugin,tip,data)
            eq(#tip.pieces,#tip.rows,"one rich piece per tooltip row")
        else
            plugin({Line=function(l,r)tip:AddDoubleLine(l,r)end,Text=function(text)tip:AddLine(text)end},data)
        end
    end
    return tip.rows
end
clear(2589)
Mock.event("ADDON_LOADED","AltSteward");Mock.event("PLAYER_LOGIN");Mock.event("PLAYER_ENTERING_WORLD");Mock.drain()
local now=Mock.now
local function snap(count,age)
    return {at=now-age,items=count>0 and {{id=2589,count=count}} or {}}
end
local function dl(count) return {{section="bags",items={{"item:2589",count}}}} end
local guid="Player-1-bank"
A.db.characters[guid]={name="Banker",faction="Alliance",bags=snap(2,300),bank=snap(78,7200),mail=snap(12,1800)}
A.db.characters[guid].mail.items[1].expires=now+120
A.db.characters[Mock.guid].name="Requester"
A.db.characters[Mock.guid].bags=snap(89,60)
A.db.characters["Player-2-empty"]={name="Empty",faction="Alliance",bags=snap(0,60)}
A.db.characters["Player-2-opposite"]={name="Other side",faction="Horde",bank=snap(40,60),mail=snap(2,90)}
DaylightUIDB={characters={
    old={guid=guid,inventory={time=now-600,bags=dl(14),bankTime=now-10800,bank=dl(15)}},
    newer={guid=guid,inventory={time=now-60,bags=dl(20),bankTime=now-14400,bank=dl(31)}},
    unknown={guid="Player-orphan",inventory={time=now,bags=dl(555)}}}}
local scans=0
C_Container.GetContainerItemInfo=function(_,slot)
    scans=scans+1
    return {itemID=2589,stackCount=15}
end
local rows=fill(2589)
eq(#rows,1,"one compact row on repeated post calls")
eq(rows[1][2],"Bags + bank 128  ·  Mail 12","live, freshest by location and independent mail")
eq(fill(888)[1][2],"Bags + bank 0  ·  Mail 0","recycled tooltip shows measured zero")
eq(scans,2,"no per-hover inventory scan")
A.SetBothFactions(true)
eq(fill(2589)[1][2],"Bags + bank 168  ·  Mail 14","opting in updates cached bag, bank and mail totals")
A.SetBothFactions(false)
eq(fill(2589)[1][2],"Bags + bank 128  ·  Mail 12","opting out drops the other faction from the cache")
local before=refreshes
shift=true;Mock.event("MODIFIER_STATE_CHANGED","LSHIFT")
eq(refreshes,before+1,"refresh item under pointer")
rows=fill(2589)
eq(#rows,5,"three GUIDs and key")
eq(rows[2][2],"Bags 20 (1m)  Bank 78 (2h)  Mail 12 (30m)","separate snapshot ages")
eq(rows[3][2],"Bags 0 (1m)  Bank ?  Mail ?","measured zero versus missing storage")
eq(rows[4][2],"Bags 30 (live)  Bank ?  Mail ?","live requester")
shift=false
for _,look in ipairs({"rich","simple"}) do
    style=look
    eq(#fill(2589),1,look.." compact")
    shift=true;Mock.event("MODIFIER_STATE_CHANGED","RSHIFT")
    eq(#fill(2589),look=="rich" and 6 or 5,look.." shift detail")
    if look=="rich" then eq(tip.rows[3][1],"Banker    20 (1m) / 78 (2h) / 12 (30m)","wrapping row preserves name") end
    shift=false;Mock.event("MODIFIER_STATE_CHANGED","RSHIFT")
    local first=fill(999)[1]
    eq(first[2] or first[1],look=="rich" and "Last known · Shift    0 stored  ·  Mail 0" or "Bags + bank 0  ·  Mail 0",look.." clear on reuse")
end
style=nil
Mock.now=now+121
eq(fill(2589)[1][2],"Bags + bank 128  ·  Mail 0","expired attachments excluded")
A.db.accountBank=snap(11,60)
DaylightUIDB.accountBank={time=now,tabs=dl(5)}
DaylightUIDB.characters.old.inventory.bankTime=now
A.InvalidateCounts()
eq(fill(2589)[1][2],"Bags + bank 70  ·  Mail 0","freshest independent GUID records and one shared bank")
check(A.SetCharacterHidden(guid,true),"hide")
eq(fill(2589)[1][2],"Bags + bank 35  ·  Mail ?","hidden record removed, no mailbox observed")
C_Container.GetContainerItemInfo=function()error("unreadable")end
Mock.event("BAG_UPDATE_DELAYED")
eq(fill(2589)[1][2],"Bags + bank 94  ·  Mail ?","failed live read falls back")
SlashCmdList.ALTSTEWARD("counts off")
eq(#fill(2589),0,"off standard")
style="rich";eq(#fill(2589),0,"off rich")
SlashCmdList.ALTSTEWARD("counts on")
eq(#fill(2589),1,"on rich")
style=nil
clear(2589);post(tip,{})
eq(#tip.rows,1,"link fallback")
print(n.." item tooltip checks passed")
