local _, A = ...
local index, installed, daylight
local function refresh(tip)
    if not tip or A.Read(tip.IsForbidden,tip) or not A.Read(tip.IsShown,tip) then return end
    local _,link=A.Read(tip.GetItem,tip)
    if type(link)=="string" and not (issecretvalue and issecretvalue(link)) then
        A.Read(tip.RefreshDataNextUpdate or tip.RefreshData,tip)
    end
end
local function refreshItems()
    refresh(GameTooltip)
    refresh(ItemRefTooltip)
end
function A.CountsEnabled()
    return A.db and A.db.options.tooltipCounts~=false
end
function A.InvalidateCounts()
    index=nil
    if A.CountsEnabled() then refreshItems() end
end
function A.SetCounts(enabled)
    A.db.options.tooltipCounts=enabled==true
    index=nil
    if A.View.countToggle then A.View.countToggle:SetLabel(enabled and "Tooltip counts on" or "Tooltip counts off") end
    refreshItems()
end

-- Index only on demand, once per inventory change. Missing snapshots stay
-- nil. An observed location with no matching item is a measured zero.
local function build(now)
    local result={rows={},expires=math.huge}
    local function observe(snapshot,live)
        if type(snapshot)~="table" or not A.Number(snapshot.at) or snapshot.at<=0 or type(snapshot.items)~="table" then return end
        local obs={at=snapshot.at,live=live,counts={}}
        for _,item in ipairs(snapshot.items) do
            if not item.expires or item.expires>now then
                if not A.Number(item.id) or not A.Number(item.count) then return end
                obs.counts[item.id]=(obs.counts[item.id] or 0)+item.count
                if item.expires then result.expires=math.min(result.expires,item.expires) end
            end
        end
        return obs
    end
    local current=A.Read(UnitGUID,"player")
    for _,c in ipairs(A.VisibleCharacters()) do
        local live=c.guid==current and observe(A.CarriedBags(),true)
        result.rows[#result.rows+1]={name=c.name,bags=live or observe(A.Inventory(c,"bags")),
            bank=observe(A.Inventory(c,"bank")),mail=observe(A.Inventory(c,"mail"))}
    end
    result.shared=observe(A.AccountBank())
    return result
end
local function age(obs,now)
    if obs.live then return "live" end
    local s=now-obs.at
    if s<60 then return "now" end
    if s<3600 then return math.floor(s/60).."m" end
    if s<86400 then return math.floor(s/3600).."h" end
    return math.floor(s/86400).."d"
end
local function render(id,line,wrapped)
    if not A.CountsEnabled() or not id or id<=0 then return end
    local now=A.Now()
    if not index or index.expires<=now then index=build(now) end
    local function add(total,obs)
        if not obs then return total end
        return (total or 0)+(obs.counts[id] or 0)
    end
    local function value(obs)
        return obs and ((obs.counts[id] or 0).." ("..age(obs,now)..")") or "?"
    end
    -- Do not add mail to inventory, infer in-flight deliveries or include auctions.
    local stock,mail=add(nil,index.shared),nil
    for _,row in ipairs(index.rows) do
        stock=add(add(stock,row.bags),row.bank)
        mail=add(mail,row.mail)
    end
    local expanded=A.Read(IsShiftKeyDown)
    local label=expanded and "Last known" or "Last known · Shift"
    if wrapped then
        -- Rich cards cap their width and truncate row labels first. Let
        -- character names and large counts wrap instead of losing names.
        wrapped(label.."    "..(stock or "?").." stored  ·  Mail "..(mail or "?"))
    else
        line(label,"Bags + bank "..(stock or "?").."  ·  Mail "..(mail or "?"))
    end
    if expanded then
        if wrapped then line("Character","Bags / Bank / Mail") end
        for _,row in ipairs(index.rows) do
            if wrapped then
                wrapped(row.name.."    "..value(row.bags).." / "..value(row.bank).." / "..value(row.mail))
            else
                line(row.name,"Bags "..value(row.bags).."  Bank "..value(row.bank).."  Mail "..value(row.mail))
            end
        end
        if index.shared then line("Account bank","Shared "..value(index.shared)) end
        line("? Unobserved","Auctions excluded")
    end
end
local function linkID(link)
    if type(link)=="string" and not (issecretvalue and issecretvalue(link)) then return tonumber(link:match("item:(%d+)")) end
end
local seen={}
local function standard(tip,data)
    if (tip~=GameTooltip and tip~=ItemRefTooltip) or not tip or not A.CountsEnabled() or A.Read(tip.IsForbidden,tip) then return end
    if daylight and A.Read(daylight.TooltipStyle) then return end
    local id=data and A.Number(data.id)
    if not id then
        local _,link=A.Read(tip.GetItem,tip)
        id=linkID(link)
    end
    if not id or seen[tip]==id then return end
    if seen[tip]==nil then tip:HookScript("OnTooltipCleared",function(self) seen[self]=false end) end
    seen[tip]=id
    render(id,function(left,right) tip:AddDoubleLine(left,right,.67,.83,.98,1,1,1) end)
end
function A.InstallCounts()
    if installed then return end
    installed=true
    local api=DaylightUI and DaylightUI.API
    local me=api and api.major==1 and A.Read(api.For,"AltSteward")
    if me and api.TooltipStyle and A.Read(me.AddTooltipLines,"item",function(lines,data)
        render(A.Number(data.itemID) or linkID(data.link),lines.Line,data.style=="rich" and lines.Text)
    end) then daylight=api end
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item,standard)
    else
        for _,tip in ipairs({GameTooltip,ItemRefTooltip}) do
            if A.Read(tip.HasScript,tip,"OnTooltipSetItem") then tip:HookScript("OnTooltipSetItem",standard) end
        end
    end
    local events=CreateFrame("Frame")
    events:RegisterEvent("MODIFIER_STATE_CHANGED")
    events:RegisterEvent("BAG_UPDATE_DELAYED")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:SetScript("OnEvent",function(_,event,key)
        if event~="MODIFIER_STATE_CHANGED" then A.InvalidateCounts()
        elseif A.CountsEnabled() and (key=="LSHIFT" or key=="RSHIFT") then refreshItems() end
    end)
end
