local _, A = ...
A.VERSION = "0.12.1"

function A.Number(value)
    if issecretvalue and issecretvalue(value) then return end
    if type(value) == "number" and value == value and math.abs(value) < math.huge then return value end
end

function A.Read(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b, c, d, e, f, g, h, i, j, k, l, m = pcall(fn, ...)
    if ok and not (issecretvalue and issecretvalue(a)) then return a, b, c, d, e, f, g, h, i, j, k, l, m end
end

function A.Now() return A.Read(GetServerTime) or time() end
function A.CurrentRuleset()
    if not A.Read(RegionalUniqueNamesEnabled) then return end
    local rules = Enum and Enum.GameRule
    local active = C_GameRules and C_GameRules.IsGameRuleActive
    if not (active and rules and rules.PvPRuleset and rules.RPRuleset) then return end
    local pvp, rp = A.Read(active, rules.PvPRuleset), A.Read(active, rules.RPRuleset)
    if type(pvp) ~= "boolean" or type(rp) ~= "boolean" then return end
    if rules.HardcoreRuleset and A.Read(active, rules.HardcoreRuleset) then return "Hardcore" end
    if pvp then return rp and "RPvP" or "PvP" end
    return rp and "RP" or "PvE"
end
function A.Duration(seconds)
    if not A.Number(seconds) then return "Unknown" end
    if seconds <= 0 then return "Ready" end
    if seconds < 3600 then return math.ceil(seconds / 60) .. "m" end
    if seconds < 86400 then return math.floor(seconds / 3600) .. "h " .. math.floor(seconds % 3600 / 60) .. "m" end
    return math.floor(seconds / 86400) .. "d " .. math.floor(seconds % 86400 / 3600) .. "h"
end
function A.Age(at)
    return A.Number(at) and (A.Duration(math.max(1, A.Now() - at)) .. " ago") or "Not recorded"
end
function A.Money(copper)
    if not A.Number(copper) then return "—" end
    return ("%dg %ds %dc"):format(math.floor(copper / 10000), math.floor(copper % 10000 / 100), math.floor(copper % 100))
end
function A.Init()
    AltStewardDB = type(AltStewardDB) == "table" and AltStewardDB or {}
    local db = AltStewardDB
    db.version = 1
    db.characters = type(db.characters) == "table" and db.characters or {}
    db.hiddenCharacters = type(db.hiddenCharacters) == "table" and db.hiddenCharacters or {}
    db.options = type(db.options) == "table" and db.options or {}
    A.db = db
end

local function shallow(record)
    local copy = {}
    for key, value in pairs(type(record) == "table" and record or {}) do copy[key] = value end
    return copy
end

function A.BothFactions()
    local choices = A.db and A.db.options.bothFactions
    return type(choices) == "table" and choices[A.Read(UnitGUID, "player")] == true
end

function A.SetBothFactions(enabled)
    local guid = A.Read(UnitGUID, "player")
    if not guid then return end
    local options = A.db.options
    if type(options.bothFactions) ~= "table" then options.bothFactions = {} end
    options.bothFactions[guid] = enabled == true or nil
    A.InvalidateCounts()
    A.View.offset = 0
    A.View:Refresh()
end

-- Merge identities by GUID only. A similar name is never evidence that two
-- records are the same character, faction, ruleset or bank recipient.
local function collectCharacters(forDisplay)
    local rows = {}
    for guid, record in pairs(type(ForeverRosterDB) == "table" and ForeverRosterDB or {}) do
        if type(guid) == "string" and guid:match("^Player%-") and type(record) == "table" then rows[guid] = shallow(record) end
    end
    for guid, record in pairs(A.db.characters) do
        if type(record) == "table" and type(guid) == "string" and guid:match("^Player%-") then
            local row = rows[guid] or {}
            local identity = shallow(row)
            for k, v in pairs(record) do row[k] = v end
            -- Older versions could record zero during logout. Treat those
            -- readings as unknown until the next in-world observation.
            if row.money==0 and row.moneyAt and not row.moneyVerified then
                row.money,row.moneyAt=nil,nil
            end
            if record.skills then row.skillsAt=record.skillsAt or record.professionsAt end
            if (identity.observedAt or 0) > (record.observedAt or 0) then
                for _,k in ipairs({"name","class","race","faction","realm","level","observedAt"}) do
                    if identity[k]~=nil then row[k]=identity[k] end
                end
            end
            if (identity.professionsAt or 0) > (record.professionsAt or 0) then
                row.professions,row.professionsAt=identity.professions,identity.professionsAt
            end
            rows[guid] = row
        end
    end
    -- Read existing Daylight snapshots without writing to Daylight's database.
    local root = DaylightUIDB
    for _, record in pairs(type(root) == "table" and type(root.characters) == "table" and root.characters or {}) do
        local guid = type(record) == "table" and record.guid
        local inv = type(record) == "table" and record.inventory
        if rows[guid] and type(inv) == "table" then
            -- A renamed character can have multiple Daylight records. Each
            -- storage location has its own observation time.
            local latest = rows[guid].daylightInventory or {}
            if type(inv.bags)=="table" and #inv.bags>0 and A.Number(inv.time) and inv.time>(latest.time or 0) then
                latest.bags,latest.time = inv.bags,inv.time
            end
            if type(inv.bank)=="table" and #inv.bank>0 and A.Number(inv.bankTime) and inv.bankTime>(latest.bankTime or 0) then
                latest.bank,latest.bankTime = inv.bank,inv.bankTime
            end
            rows[guid].daylightInventory = latest
            rows[guid].ruleset = rows[guid].ruleset or record.ruleset
            local row = rows[guid]
            if A.Number(inv.money) and (not A.Number(row.money) or
                (row.moneyFromInventory and (A.Number(inv.time) or 0) > (row.moneyAt or 0))) then
                row.money,row.moneyAt,row.moneyFromInventory = inv.money,A.Number(inv.time),true
            end
        end
    end
    local rested = A.Read(ForeverRestedLedgerAPI and ForeverRestedLedgerAPI.Rows)
    for _, rest in ipairs(type(rested) == "table" and rested or {}) do
        if rest.guid and rows[rest.guid] then rows[rest.guid].rest = rest end
    end
    local out, hidden = {}, {}
    local ownFactionOnly = forDisplay and not A.BothFactions()
    local current = A.Read(UnitGUID, "player")
    local faction = A.Read(UnitFactionGroup, "player") or (rows[current] and rows[current].faction)
    for guid, record in pairs(rows) do
        if not ownFactionOnly or guid == current or (faction and record.faction == faction) then
            if A.db.hiddenCharacters[guid] then
                hidden[guid] = A.db.hiddenCharacters[guid]
            else
                record.guid, record.name = guid, record.name or "Unknown character"
                out[#out + 1] = record
            end
        end
    end
    table.sort(out, function(a,b) if a.name == b.name then return a.guid < b.guid end return a.name < b.name end)
    return out, ownFactionOnly and hidden or A.db.hiddenCharacters
end

function A.Characters()
    local roster = collectCharacters(false)
    return roster
end

function A.VisibleCharacters()
    return collectCharacters(true)
end

function A.SetCharacterHidden(guid, hidden)
    if type(guid)~="string" or not A.db then return false end
    local records=A.db.hiddenCharacters
    if hidden then
        local current=A.Read(UnitGUID,"player")
        if not current or guid==current or records[guid] then return false end
        local record
        for _,c in ipairs(A.Characters()) do if c.guid==guid then record=c;break end end
        if not record then return false end
        local realm=record.realm
        records[guid]=record.name.." · "..(record.class or "?")..(realm and realm~="" and " · "..realm or "")
    else
        if not records[guid] then return false end
        records[guid]=nil
    end
    if A.InvalidateCounts then A.InvalidateCounts() end
    if BagSteward and BagSteward.initialized then A.Read(BagSteward.QueueScan) end
    if A.View and A.View.character==guid then A.View.character=nil end
    if A.View and A.View.window then A.View:Refresh() end
    return true
end

local requested, names = {}, {}
function A.ItemName(item)
    local key=item.link or item.id
    if key and names[key] then return names[key] end
    local name = A.Read(C_Item and C_Item.GetItemInfo or GetItemInfo, item.link or item.id)
    if type(name) == "string" then if key then names[key]=name end;return name end
    if item.name then return item.name end
    if item.id and not requested[item.id] and C_Item and C_Item.RequestLoadItemDataByID then
        requested[item.id] = true
        A.Read(C_Item.RequestLoadItemDataByID, item.id)
    end
    return "Item #" .. tostring(item.id or "?")
end

function A.Match(query, ...)
    query = (query or ""):lower():match("^%s*(.-)%s*$")
    if query == "" then return true end
    local values = {}
    for i = 1, select("#", ...) do values[#values + 1] = tostring(select(i, ...) or "") end
    local text = table.concat(values, " "):lower()
    for token in query:gmatch("%S+") do if not text:find(token, 1, true) then return false end end
    return true
end

local function savedItems(list)
    local items = {}
    for index, bag in ipairs(type(list) == "table" and list or {}) do
        for slot, value in pairs(type(bag.items) == "table" and bag.items or {}) do
            if type(value) == "table" and type(value[1]) == "string" then
                items[#items + 1] = { id = tonumber(value[1]:match("item:(%d+)")), link = value[1], count = value[2] or 1,
                    icon = value[3], quality = value[4], container = bag.id or bag.section or index, slot = slot }
            end
        end
    end
    return items
end

function A.Inventory(character, location)
    local own = character[location]
    local inv = character.daylightInventory
    local at = inv and (location == "bank" and inv.bankTime or location == "bags" and inv.time)
    if A.Number(at) and type(inv[location]) == "table" and (not own or at > (own.at or 0)) then
        return { at = at, items = savedItems(inv[location]), provider = "Daylight snapshot" }
    end
    return type(own) == "table" and own or nil
end

function A.EquippedBags(character)
    local own = character.equippedBags
    if type(own) ~= "table" or type(own.slots) ~= "table" or not A.Number(own.at) then own = nil end
    local inv = character.daylightInventory
    if not inv or not A.Number(inv.time) or type(inv.bags) ~= "table" or (own and own.at >= inv.time) then return own end
    -- Daylight saves occupied containers in equipment order, without item IDs
    -- or empty slots. Its first bags entry is the permanent backpack.
    if not inv.bags[1] or inv.bags[1].section ~= "bags" then return own end
    local slots = {}
    for _, bag in ipairs(inv.bags) do
        if bag.section == "bags" or bag.section == "profession" then
            if not A.Number(bag.size) or bag.size <= 0 then return own end
            local i = #slots
            local specialty = bag.section == "profession" or (bag.family or 0) ~= 0
            slots[i+1] = {slot=i, size=bag.size, specialty=specialty, general=i>0 and not specialty}
        end
    end
    -- When both captures describe the same layout the native one also knows
    -- the bag names and which physical slots were empty.
    if own then
        local i, same = 0, true
        for _, slot in ipairs(own.slots) do
            if slot.size > 0 then
                i = i + 1
                local other = slots[i]
                if not other or slot.size ~= other.size or (slot.specialty == true) ~= other.specialty then same = false; break end
            end
        end
        if same and i == #slots then return own end
    end
    return {at=inv.time, slots=slots, provider="Daylight snapshot"}
end

local deliveryLifetime = 30 * 86400
local function coveredSlots(character, snapshot, update)
    local all = A.db.bagUpgradeDeliveries
    local letters = all and all[character.guid]
    local covered = {}
    if not letters or not snapshot then return covered end
    local now = A.Now()
    local remaining = {}
    for _, letter in ipairs(letters) do
        if now - letter.sentAt < deliveryLifetime then
            local exact, previousSize, smaller
            for _, bag in ipairs(snapshot.slots) do
                if bag.slot == letter.slot then exact = bag end
                if bag.general and bag.size < letter.capacity and not covered[bag.slot] then
                    if bag.size == letter.size and not previousSize then previousSize = bag end
                    if not smaller or bag.size < smaller.size then smaller = bag end
                end
            end
            local physical = letter.physical and not snapshot.provider
            -- A native slot is durable across captures. Daylight omits empty
            -- slots, so its indices only identify bags within that snapshot.
            local fulfilled = physical and exact and exact.general and exact.size >= letter.capacity
                and snapshot.at >= letter.sentAt
            if not fulfilled then
                local target
                if physical then target = exact
                elseif exact and exact.general and exact.size == letter.size and not covered[exact.slot] then target = exact
                else target = previousSize or smaller end
                if target then
                    covered[target.slot] = true
                    if update and not snapshot.provider and not letter.physical then
                        letter.slot, letter.physical = target.slot, true
                    end
                end
                remaining[#remaining+1] = letter
            end
        end
    end
    if update then all[character.guid] = #remaining > 0 and remaining or nil end
    return covered
end

function A.ReconcileBagDeliveries(character)
    coveredSlots(character, character.equippedBags, true)
end

-- Called only for a bag attached to a letter the game confirmed was sent.
-- Other senders share this account ledger, including while mail is in transit.
function A.RecordBagUpgradeDelivery(upgrade)
    if type(upgrade) ~= "table" or not A.db or type(upgrade.guid) ~= "string" or type(upgrade.name) ~= "string"
        or not A.Number(upgrade.slot) or upgrade.slot < 1 or not A.Number(upgrade.at)
        or not A.Number(upgrade.size) or upgrade.size < 0
        or not A.Number(upgrade.capacity) or upgrade.capacity <= upgrade.size then return false end
    for _, c in ipairs(A.Characters()) do
        if c.guid == upgrade.guid and c.name == upgrade.name then
            local snapshot = A.EquippedBags(c)
            local all = A.db.bagUpgradeDeliveries or {}
            A.db.bagUpgradeDeliveries = all
            local letters = all[c.guid] or {}
            local now = A.Now()
            for i = #letters, 1, -1 do
                local letter = letters[i]
                if letter.forSlot == upgrade.slot and letter.at == upgrade.at and letter.capacity == upgrade.capacity then return true end
                if now - letter.sentAt >= deliveryLifetime then table.remove(letters,i) end
            end
            letters[#letters+1] = {forSlot=upgrade.slot, slot=upgrade.slot, at=upgrade.at, sentAt=now,
                size=upgrade.size, capacity=upgrade.capacity, physical=snapshot and not snapshot.provider or false}
            all[c.guid] = letters
            return true
        end
    end
    return false
end

-- Both gear and bag recommendations must pass the same routing identity checks.
function A.MailRecipients()
    local result = {}
    local guid, realm, faction = A.Read(UnitGUID,"player"), A.Read(GetRealmName), A.Read(UnitFactionGroup,"player")
    if not A.db or type(guid) ~= "string" or (faction ~= "Alliance" and faction ~= "Horde") then return result end
    local ruleset = A.CurrentRuleset()
    local realmID = guid:match("^Player%-(%d+)%-")
    local characters, names = A.Characters(), {}
    local regionNames = A.Read(RegionalUniqueNamesEnabled)
    local eligible = {}
    for _, c in ipairs(characters) do
        local otherID = c.guid:match("^Player%-(%d+)%-")
        local sameRealm
        if realm and realm ~= "" and c.realm and c.realm ~= "" then sameRealm = realm == c.realm
        elseif realmID and otherID then sameRealm = realmID == otherID end
        if sameRealm ~= false and (not c.faction or c.faction == faction)
            and (not ruleset or not c.ruleset or ruleset == c.ruleset) and type(c.name) == "string" then
            local name = c.name:lower()
            names[name] = (names[name] or 0) + 1
            if sameRealm and c.guid ~= guid and c.faction == faction and name ~= "unknown character" and name ~= ""
                and (not regionNames or c.name:match("^%S+ %S")) then eligible[#eligible+1] = c end
        end
    end
    for _, c in ipairs(eligible) do
        if names[c.name:lower()] == 1 then result[#result+1] = c end
    end
    return result
end

function A.BagUpgradeSlots()
    local result = {}
    for _, c in ipairs(A.MailRecipients()) do
        local snapshot = A.EquippedBags(c)
        local covered = coveredSlots(c, snapshot)
        for _, slot in ipairs(snapshot and snapshot.slots or {}) do
            if slot.general and slot.slot > 0 and not covered[slot.slot] and A.Number(slot.size) and slot.size >= 0 then
                result[#result+1] = {guid=c.guid, name=c.name, level=c.level, slot=slot.slot, size=slot.size, at=snapshot.at}
            end
        end
    end
    table.sort(result, function(a,b)
        if a.size ~= b.size then return a.size < b.size end
        if a.name ~= b.name then return a.name < b.name end
        if a.guid ~= b.guid then return a.guid < b.guid end
        return a.slot < b.slot
    end)
    return result
end

function A.AccountBank()
    local account=A.db.accountBank
    local external=type(DaylightUIDB)=="table" and DaylightUIDB.accountBank
    if type(external)=="table" and A.Number(external.time) and type(external.tabs)=="table" and #external.tabs>0
        and (not account or external.time>(account.at or 0)) then
        return {at=external.time,items=savedItems(external.tabs)}
    end
    return account
end

function A.GuildInfo(c)
    local g=c.guild
    if type(g)=="table" and A.Number(g.at) then
        if g.member==false then return "unguilded","Unguilded",nil,g.at end
        if type(g.name)=="string" and g.name~="" then
            local realm=g.realm or c.realm or ""
            return "guild:"..g.name.."@"..realm,g.name,g.rank,g.at,realm
        end
    end
    return "unknown","Guild not recorded"
end

function A.GuildOptions(characters)
    local keys,labels,names,realms={},{all="All guilds",unguilded="Unguilded",unknown="Guild not recorded"},{},{}
    for _,c in ipairs(characters) do
        local key,name,_,_,realm=A.GuildInfo(c)
        if not labels[key] then
            keys[#keys+1]=key
            labels[key],realms[key]=name,realm
            names[name]=(names[name] or 0)+1
        end
    end
    table.sort(keys)
    for _,key in ipairs(keys) do
        if names[labels[key]]>1 then labels[key]=labels[key].." · "..(realms[key]~="" and realms[key] or "Unknown realm") end
    end
    table.insert(keys,1,"all")
    keys[#keys+1]="unguilded"
    keys[#keys+1]="unknown"
    return keys,labels
end

function A.Query(tab, query, selected, characters)
    local rows = {}
    characters = characters or A.VisibleCharacters()
    for _, c in ipairs(characters) do
        if not selected or selected == c.guid then
            if tab == "roster" then
                local key,name,rank=A.GuildInfo(c)
                if A.Match(query, c.name, c.class, c.faction, c.zone, c.professions, name, rank) then
                    rows[#rows + 1] = { kind = "character", character = c, title = c.name, guildKey=key, guildLabel=name,
                        sub = ("%s · Level %s · %s"):format(c.class or "?", c.level or "?", c.zone or "Unknown location") }
                end
            elseif tab == "progress" then
                A.AddProgressRows(rows,c,query)
            elseif tab == "bags" then
                local snapshot = A.EquippedBags(c)
                for _, bag in ipairs(snapshot and snapshot.slots or {}) do
                    if bag.slot > 0 then
                        local use = bag.specialty and "Specialty bag" or bag.general and "General bag" or "Equipped bag"
                        local name = bag.size == 0 and "Empty bag slot" or (bag.id or bag.link) and A.ItemName(bag) or use
                        if A.Match(query, name, c.name, use, bag.size .. " slots") then
                            rows[#rows+1] = {kind="bag", character=c, item=bag, snapshot=snapshot, title=name,
                                usage=use, sub=c.name .. " · " .. (bag.size == 0 and "Available" or (bag.size .. " slots"))}
                        end
                    end
                end
            elseif tab == "items" then
                for _, place in ipairs({ "bags", "bank", "gear", "mail" }) do
                    local snapshot = A.Inventory(c, place)
                    for _, item in ipairs(snapshot and snapshot.items or {}) do
                        local name = A.ItemName(item)
                        if A.Match(query, name, item.id, c.name, place) then
                            rows[#rows + 1] = { kind = "item", character = c, item = item, snapshot = snapshot,
                                title = name, sub = c.name .. " · " .. place .. " · ×" .. (item.count or 1), place = place }
                        end
                    end
                end
            elseif tab == "recipes" then
                for _, skill in ipairs(c.skills or {}) do
                    if A.Match(query, skill.name, c.name, "profession") then
                        rows[#rows+1]={kind="profession",character=c,skill=skill,
                            title=skill.name,sub=c.name.." · "..skill.rank.." / "..skill.maximum,
                            snapshot={at=c.skillsAt or c.professionsAt},recipe=skill}
                    end
                end
                for _, profession in pairs(c.recipes or {}) do
                    for _, recipe in ipairs(profession.items or {}) do
                        if A.Match(query, recipe.name, recipe.id, profession.name, c.name) then
                            rows[#rows + 1] = { kind = "recipe", character = c, recipe = recipe, snapshot = profession,
                                title = recipe.name, sub = c.name .. " · " .. profession.name }
                        end
                    end
                end
            elseif tab == "spells" then
                for _, spell in ipairs(c.spells and c.spells.items or {}) do
                    local rank = spell.rankText or (spell.rank and "Rank " .. spell.rank)
                    if A.Match(query, spell.name, c.name, spell.line, rank, spell.id) then
                        local sub = c.name .. " · " .. spell.line
                        rows[#rows+1] = {kind="spell", character=c, spell=spell, snapshot=c.spells,
                            title=spell.name, sub=rank and (sub .. " · " .. rank) or sub}
                    end
                end
            elseif tab == "talents" then
                for _, tree in ipairs(c.talents and c.talents.trees or {}) do
                    for _, talent in ipairs(tree.talents) do
                        local rank = tostring(talent.rank) .. (talent.maxRank and "/" .. talent.maxRank or "")
                        if A.Match(query, talent.name, c.name, tree.name, rank, talent.spellID) then
                            rows[#rows+1] = {kind="talent", character=c, talent=talent, tree=tree, snapshot=c.talents,
                                title=talent.name, sub=c.name .. " · " .. tree.name .. " · " .. rank}
                        end
                    end
                end
            elseif tab == "reputation" then
                for _, faction in ipairs(c.reputation and c.reputation.items or {}) do
                    if A.Match(query, faction.name, c.name) then
                        rows[#rows + 1] = { kind = "reputation", character = c, faction = faction, snapshot = c.reputation,
                            title = faction.name, sub = c.name .. " · " .. (faction.standing or "Unknown") }
                    end
                end
            elseif tab == "lockouts" then
                for _, lock in ipairs(c.lockouts and c.lockouts.items or {}) do
                    if lock.resetAt > A.Now() and A.Match(query, lock.name, c.name) then
                        rows[#rows + 1] = { kind = "lockout", character = c, lock = lock, snapshot = c.lockouts,
                            title = lock.name, sub = c.name .. " · " .. A.Duration(lock.resetAt - A.Now()) .. " until reset" }
                    end
                end
            end
        end
    end
    local account=A.AccountBank()
    if tab == "items" and not selected and type(account) == "table" then
        for _, item in ipairs(account.items or {}) do
            local name = A.ItemName(item)
            if A.Match(query, name, item.id, "account bank") then rows[#rows + 1] = {
                kind = "item", item = item, snapshot = account, title = name,
                sub = "Account bank · ×" .. (item.count or 1), place = "account bank" } end
        end
    end
    if tab ~= "roster" then table.sort(rows, function(a,b)
        if tab == "bags" then
            if a.character.name ~= b.character.name then return a.character.name < b.character.name end
            if a.character.guid ~= b.character.guid then return a.character.guid < b.character.guid end
            return a.item.slot < b.item.slot
        end
        if a.title ~= b.title then return a.title < b.title end
        if tab == "spells" then
            if a.character.name ~= b.character.name then return a.character.name < b.character.name end
            if a.character.guid ~= b.character.guid then return a.character.guid < b.character.guid end
            if a.spell.rank ~= b.spell.rank then return (a.spell.rank or 0) > (b.spell.rank or 0) end
            return a.spell.id < b.spell.id
        end
        if a.sub ~= b.sub then return a.sub < b.sub end
        return (a.item and a.item.slot or 0) < (b.item and b.item.slot or 0)
    end) end
    return rows, characters
end

function A.RowKey(row)
    if not row then return end
    local item=row.item or row.recipe or row.faction or row.lock or row.skill or row.spell or row.talent or row.quest or {}
    return table.concat({row.kind,row.character and row.character.guid or "account",row.place or "",
        tostring(item.container or ""),tostring(item.letter or ""),tostring(item.slot or ""),
        tostring(item.id or item.nodeID or item.line or ""),item.link or row.title or ""},"\031")
end
