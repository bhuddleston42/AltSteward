local _, A = ...
A.VERSION = "0.2.0"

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
    db.options = type(db.options) == "table" and db.options or {}
    A.db = db
end

local function shallow(record)
    local copy = {}
    for key, value in pairs(type(record) == "table" and record or {}) do copy[key] = value end
    return copy
end

-- Merge identities by GUID only. A similar name is never evidence that two
-- records are the same character, faction, ruleset or bank recipient.
function A.Characters()
    local rows = {}
    for guid, record in pairs(type(ForeverRosterDB) == "table" and ForeverRosterDB or {}) do
        if type(guid) == "string" and guid:match("^Player%-") and type(record) == "table" then rows[guid] = shallow(record) end
    end
    for guid, record in pairs(A.db.characters) do
        if type(record) == "table" and type(guid) == "string" and guid:match("^Player%-") then
            local row = rows[guid] or {}
            local identity = shallow(row)
            for k, v in pairs(record) do row[k] = v end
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
            rows[guid].daylightInventory = inv
            if not A.Number(rows[guid].money) and A.Number(inv.money) then rows[guid].money = inv.money end
        end
    end
    local rested = A.Read(ForeverRestedLedgerAPI and ForeverRestedLedgerAPI.Rows)
    for _, rest in ipairs(type(rested) == "table" and rested or {}) do
        if rest.guid and rows[rest.guid] then rows[rest.guid].rest = rest end
    end
    local out = {}
    for guid, record in pairs(rows) do
        record.guid, record.name = guid, record.name or "Unknown character"
        out[#out + 1] = record
    end
    table.sort(out, function(a,b) if a.name == b.name then return a.guid < b.guid end return a.name < b.name end)
    return out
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

function A.Query(tab, query, selected)
    local rows, characters = {}, A.Characters()
    for _, c in ipairs(characters) do
        if not selected or selected == c.guid then
            if tab == "roster" and A.Match(query, c.name, c.class, c.faction, c.zone, c.professions) then
                rows[#rows + 1] = { kind = "character", character = c, title = c.name,
                    sub = ("%s · Level %s · %s"):format(c.class or "?", c.level or "?", c.zone or "Unknown location") }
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
    local account=A.db.accountBank
    local external=type(DaylightUIDB)=="table" and DaylightUIDB.accountBank
    if type(external)=="table" and A.Number(external.time) and type(external.tabs)=="table"
        and (not account or external.time>(account.at or 0)) then account={at=external.time,items=savedItems(external.tabs)} end
    if tab == "items" and not selected and type(account) == "table" then
        for _, item in ipairs(account.items or {}) do
            local name = A.ItemName(item)
            if A.Match(query, name, item.id, "account bank") then rows[#rows + 1] = {
                kind = "item", item = item, snapshot = account, title = name,
                sub = "Account bank · ×" .. (item.count or 1), place = "account bank" } end
        end
    end
    if tab ~= "roster" then table.sort(rows, function(a,b)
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
    local item=row.item or row.recipe or row.faction or row.lock or row.skill or row.spell or row.talent or {}
    return table.concat({row.kind,row.character and row.character.guid or "account",row.place or "",
        tostring(item.container or ""),tostring(item.letter or ""),tostring(item.slot or ""),
        tostring(item.id or item.nodeID or item.line or ""),item.link or row.title or ""},"\031")
end
