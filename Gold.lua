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

-- Daylight's data text API forwards only the two strings. Inline colors also
-- survive LibDataBroker displays that repaint the tooltip's default colors.
local function tint(hex, text)
    return "|cff" .. hex .. text .. "|r"
end
local heading, muted, gold = "66d9ff", "adb5c2", "ffd45c"

local function character(c)
    local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class]
    if not color then return c.name end
    return tint(("%02x%02x%02x"):format(math.floor(color.r*255+.5), math.floor(color.g*255+.5), math.floor(color.b*255+.5)), c.name)
end

local function coins(amount, color)
    local g, s, c = math.floor(amount / 10000), math.floor(amount / 100) % 100, amount % 100
    -- Keep the lower denominations in columns without a column of zero gold.
    local major = g > 0 and tint(color or gold, g.."g").."  " or ""
    local minor = amount >= 100 and tint(color or "d1d9e5", (g > 0 and "%02ds" or "%ds"):format(s)).."  " or ""
    return major .. minor .. tint(color or "efa374", (amount >= 100 and "%02dc" or "%dc"):format(c))
end

local function tooltip(line, text)
    local guid = A.Read(UnitGUID, "player")
    local current = guid and owner == guid and live
    local rows = A.RealmRoster(A.Characters())
    local total, known, missing, fallback = 0, 0, 0, false
    local balances, player = {}, nil
    for _, c in ipairs(rows or {}) do
        -- Only Alt Steward roster members belong in this total.
        if A.db.characters[c.guid] then
            local money = c.guid == guid and current or A.Number(c.money)
            if money then total, known = total + money, known + 1
            else missing = missing + 1 end
            if c.guid == guid and current then
                player = c
            else
                balances[#balances+1] = {character=c, money=money}
            end
        end
    end
    if current then
        line(player and character(player).." "..tint(muted, "(you)") or "This character", coins(current))
        local delta = current - start
        local change = delta == 0 and tint(muted, "No change") or
            (delta > 0 and "+" or "-")..coins(math.abs(delta), delta > 0 and "62e89a" or "ff867c")
        line("This session", change)
    end
    if not rows then return text(tint(muted, "Waiting for character information.")) end
    if known > 0 then
        local label = missing > 0 and ("Recorded total ("..known.."/"..(known+missing)..")") or "Total (both factions)"
        line(tint(gold, label), coins(total))
    end
    table.sort(balances, function(a, b)
        if a.money == b.money then return a.character.name < b.character.name end
        return (a.money or -1) > (b.money or -1)
    end)
    if #balances > 0 then
        text(" ")
        line(tint(heading, player and "Other characters" or "Character"), tint(heading, "Balance"))
    end
    for _, b in ipairs(balances) do
        local c = b.character
        local saved = c.moneyFromInventory and c.guid ~= guid
        line(character(c) .. (saved and tint(muted, " *") or ""),
            b.money and coins(b.money) or tint(muted, "Log in to refresh"))
        fallback = fallback or saved
    end
    if fallback then text(tint(muted, "* Last saved Daylight balance")) end
    text(" ")
    line(tint(muted, "Left-click"), "Open bags")
    line(tint(muted, "Right-click"), "Open Alt Steward")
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
        tooltip=function(tip) tooltip(tip.Line, tip.Text or tip.Hint) end,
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
                    if tip.AddDoubleLine then tip:AddDoubleLine(k,v,1,1,1,1,1,1)
                    else tip:AddLine(k.."  "..v) end
                end, function(text) tip:AddLine(text,.8,.85,.9) end)
            end,
        })
    end
end
