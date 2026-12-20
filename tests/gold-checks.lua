local A, objects, spec, rows = TestAddon, {}, nil, {}
local n=0
local function check(ok,label) assert(ok,label);n=n+1 end
LibStub=function(name)
    if name=="LibDataBroker-1.1" then return {NewDataObject=function(_,key,obj)objects[key]=obj;return obj end} end
end
DaylightUI={API={major=1,For=function()return {
    AddDataText=function(key,s)assert(key=="gold");spec=s;return true end,
    UpdateDataText=function(key)assert(key=="gold")end,
} end},CoinIcon=function(kind)return "["..kind.."]" end}
local function event(e)Mock.event(e);Mock.drain()end
Mock.event("ADDON_LOADED","AltSteward");event("PLAYER_LOGIN");event("PLAYER_ENTERING_WORLD")
local broker=objects["Alt Steward Gold"]
local c=A.db.characters[Mock.guid]
check(objects["Alt Steward"].type=="launcher" and broker.type=="data source","both objects")
local function hover()
    rows={}
    spec.tooltip({Line=function(k,v)rows[k]=v end,Hint=function()end})
    return rows
end
for _,case in ipairs({{0,"0c","0[copper]"},{99,"99c","99[copper]"},{100,"1s","1[silver]"},
        {9999,"99s","99[silver]"},{10000,"1g","1[gold]"},{13789,"1g","1[gold]"}}) do
    Mock.money=case[1];event("PLAYER_MONEY")
    local label,value=spec.text()
    check(label==nil and value==case[3] and broker.text==case[2],"compact "..case[2])
end
check(hover()["Earned this session"]==A.Money(1739),"session profit")
Mock.money=0;event("PLAYER_LEAVING_WORLD")
check(c.money==13789,"teardown zero")
Mock.money=103;event("PLAYER_ENTERING_WORLD")
check(hover()["Spent this session"]==A.Money(11947),"session loss across zones")
Mock.money=0;Mock.event("PLAYER_MONEY");Mock.event("PLAYER_LOGOUT")
check(c.money==0 and c.moneyVerified,"spent last copper immediately before logout")
Mock.money=200;event("PLAYER_ENTERING_WORLD")
A.db.characters["Player-1-bank"]={name="Bank",money=15900,faction="Horde",realm="Forever"}
A.db.characters["Player-1-old"]={name="Old",money=0,moneyAt=1,faction="Horde",realm="Forever"}
local tip=hover()
check(tip.Bank==A.Money(15900) and tip.Unknown==nil and tip.Old=="Log in to refresh","both factions, unverified zero")
check(tip["Recorded total (2/3)"]==A.Money(16100),"partial total")
A.db.hiddenCharacters["Player-1-bank"]="Bank"
check(not hover().Bank,"hidden alt")
print(n.." gold checks passed")
