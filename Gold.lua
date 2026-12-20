local _, A = ...
local title = "Alt Steward Gold"
local broker, panel, live, start, owner

-- Match the native slot, including its coin art and separator. The long
-- and short variants must have exactly the same width even with labels on.
local function compact(amount, ui)
    if not amount then return "—" end
    local n, kind = amount, "copper"
    if amount >= 10000 then n, kind = math.floor(amount / 10000), "gold"
    elseif amount >= 100 then n, kind = math.floor(amount / 100), "silver" end
    if ui and ui.CoinIcon then
        return (ui.Thousands and ui.Thousands(n) or tostring(n)) .. ui.CoinIcon(kind)
    end
    return n .. kind:sub(1, 1)
end

-- Read the session before the first deferred character scan. Keep the
-- baseline across zones, never across characters. Never start it at logout.
function A.ObserveGold(c, leaving)
    local guid = A.Read(UnitGUID, "player")
    if not guid or (c and c.guid ~= guid) then return end
    local amount = A.Number(A.Read(GetMoney))
    if not amount or amount < 0 then return end
    if leaving and amount == 0 then
        if guid ~= owner or not live then return end
        amount = live
        if c and c.moneyVerified and c.money == amount then return end
    end
    if owner ~= guid then
        owner, start, live = guid, amount, nil
    end
    if c then
        c.money, c.moneyAt, c.moneyVerified = amount, A.Now(), true
    end
    if leaving or live == amount then return end
    live = amount
    if broker then broker.text = compact(live) end
    if panel and panel.UpdateDataText then panel.UpdateDataText("gold") end
end

local function tooltip(line, hint)
    local guid = A.Read(UnitGUID, "player")
    local current = guid and owner == guid and live
    if current then
        line("This character", A.Money(current))
        local delta = current - start
        line(delta < 0 and "Spent this session" or "Earned this session", A.Money(math.abs(delta)))
    end
    local rows = A.RealmRoster(A.Characters())
    if not rows then return hint("Waiting for character information.") end
    local total, known, missing, fallback = 0, 0, 0, false
    local balances = {}
    for _, c in ipairs(rows) do
        local money = c.guid == guid and current or A.Number(c.money)
        -- Only Alt Steward roster members belong in this total. A historical
        -- identity in another addon is not a character enrollment.
        if A.db.characters[c.guid] then
            balances[#balances+1] = {name=c.name, money=money, saved=c.moneyFromInventory and c.guid ~= guid}
            if money then total, known = total + money, known + 1
            else missing = missing + 1 end
        end
    end
    table.sort(balances, function(a, b)
        if a.money == b.money then return a.name < b.name end
        return (a.money or -1) > (b.money or -1)
    end)
    for _, b in ipairs(balances) do
        line(b.name .. (b.saved and " *" or ""), b.money and A.Money(b.money) or "Log in to refresh")
        fallback = fallback or b.saved
    end
    if known > 0 then
        line(missing > 0 and ("Recorded total ("..known.."/"..#balances..")") or "Total (both factions)", A.Money(total))
    end
    if fallback then hint("* Last saved Daylight balance") end
    hint("Left-click for bags. Right-click for Alt Steward.")
end

local function click(button)
    if button == "RightButton" then A.View:Toggle()
    elseif button == "LeftButton" then
        local bag = DaylightUIBag
        if bag and bag.IsShown and bag:IsShown() and DaylightUI and DaylightUI.Motion and DaylightUI.Motion.Vanish then
            DaylightUI.Motion.Vanish(bag)
        elseif ToggleAllBags then ToggleAllBags() end
    end
end

function A.RegisterGold(me, lib)
    if me and me.AddDataText and me.AddDataText("gold", {
        label=title,
        text=function() return nil, compact(live, DaylightUI) end,
        sample=compact(10000, DaylightUI),
        icon=function() return nil end, -- the text already includes its coin
        tooltip=function(tip) tooltip(tip.Line, tip.Hint) end,
        click=click,
    }) then panel=me end
    if lib then
        broker=lib:NewDataObject(title, {
            type="data source", label=panel and title.." (broker)" or title, text=compact(live),
            icon="Interface\\MoneyFrame\\UI-GoldIcon",
            OnClick=function(_, button) click(button) end,
            OnTooltipShow=function(tip)
                if not tip.NumLines or tip:NumLines()==0 then tip:AddLine(title) end
                tooltip(function(k,v)
                    if tip.AddDoubleLine then tip:AddDoubleLine(k,v,1,1,1,1,.82,.28)
                    else tip:AddLine(k.."  "..v) end
                end, function(text) tip:AddLine(text,.8,.85,.9) end)
            end,
        })
    end
end
