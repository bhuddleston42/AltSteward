local _, A = ...

local function text(value)
    if issecretvalue and issecretvalue(value) then return end
    if type(value) == "string" and value ~= "" then return value end
end

local function integer(value)
    local number = A.Number(value)
    if number and number >= 0 and number == math.floor(number) then return number end
end

local function learnedID(info, book, bank)
    local id, action = integer(info.spellID), integer(info.actionID)
    if not id or id == 0 then return action end
    -- Keep the exact rank ID. Only resolve a transient override back to its
    -- base cast when the game explicitly identifies which of the two is known.
    if action and action ~= id and A.Read(C_Spell and C_Spell.GetOverrideSpell, action) == id
        and A.Read(book.IsSpellKnown, id, bank) == false and A.Read(book.IsSpellKnown, action, bank) == true then
        return action, true
    end
    return id
end

local function readSpell(info, line, id, overridden)
    local name = not overridden and text(info.name) or text(A.Read(C_Spell and C_Spell.GetSpellName, id))
    if not name then return end
    local rankText = not overridden and text(info.subName) or text(A.Read(C_Spell and C_Spell.GetSpellSubtext, id))
    return { id = id, name = name, line = line, rankText = rankText,
        rank = rankText and tonumber(rankText:match("(%d+)%D*$")), passive = info.isPassive or nil }
end

-- Record positive evidence with the spellbook so offline consumers do
-- not have to inspect the current player's auras for another character.
local function reagentEconomy(book,bank)
    for _,id in ipairs({1225503,1262636,1262638,1262643,1262647,1262650,1262654,1262662}) do
        if A.Read(book.IsSpellKnown,id,bank)==true or
            A.Read(C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID,id) then return true end
    end
end

local function readBook(previous)
    local book = C_SpellBook
    if not (book and book.GetNumSpellBookSkillLines and book.GetSpellBookSkillLineInfo
        and book.GetSpellBookItemInfo) then return end
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    local spellType = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Spell or 1
    local count = integer(book.GetNumSpellBookSkillLines())
    if not count or count == 0 then return end
    local items, seen, activeLines, hidden = {}, {}, {}, {}
    local hasClassSpell = false
    local function readLine(line)
        local name = text(line.name)
        local offset, slots = integer(line.itemIndexOffset), integer(line.numSpellBookItems)
        if not name or not offset or not slots then return end
        if not line.shouldHide then activeLines[name] = true end
        for slot = offset + 1, offset + slots do
            local info = book.GetSpellBookItemInfo(slot, bank)
            if type(info) ~= "table" or info.itemType == nil then return end
            if info.itemType == spellType and not info.isOffSpec and not info.isUnlearned and not info.isTemporary then
                local id, overridden = learnedID(info, book, bank)
                if not id or id == 0 then return end
                -- Hidden is a UI visibility flag, not evidence of training.
                -- For these sections require a separate affirmative knowledge check.
                if not line.shouldHide or book.IsSpellKnown(id, bank) == true then
                    if not line.shouldHide and name ~= GENERAL and name ~= "General" then hasClassSpell = true end
                    if not seen[id] then
                        local row = readSpell(info, name, id, overridden)
                        if not row then return end
                        seen[id] = row
                        items[#items + 1] = row
                    end
                end
            end
        end
        return true
    end
    for index = 1, count do
        local line = book.GetSpellBookSkillLineInfo(index)
        if type(line) ~= "table" then return end
        local offSpec = A.Number(line.offSpecID)
        -- false means explicitly excluded. An absent key means the client did
        -- not return this line at all, which can happen during a partial load.
        local name = text(line.name)
        if name and activeLines[name] == nil then activeLines[name] = false end
        if not line.isGuild and not (offSpec and offSpec > 0) then
            if line.shouldHide then
                hidden[#hidden + 1] = line
            elseif not readLine(line) then
                return
            end
        end
    end
    if not hasClassSpell then return end
    if type(book.IsSpellKnown) == "function" then
        -- Read visible sections first so a hidden duplicate cannot steal a spell's section.
        for _, line in ipairs(hidden) do
            if not readLine(line) then return end
        end
    end
    local group = A.Number(A.Read(C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup))
    if previous then
        local confirmMissing = previous.specGroup == group and type(book.IsSpellKnown) == "function"
        for _, old in ipairs(previous.items or {}) do
            local row = seen[old.id]
            if row then
                -- A rank belongs to this exact ID. If its localized label is
                -- temporarily unavailable, keep the label last read for it.
                if not row.rankText and row.name == old.name and old.rank then
                    row.rank, row.rankText = old.rank, old.rankText
                end
            elseif confirmMissing and activeLines[old.line] ~= false and book.IsSpellKnown(old.id, bank) == true then
                return
            end
        end
    end
    -- Forever lists lower ranks in their own player-bank slots. Preserve all
    -- those IDs, including passives. Profession slots follow the counted lines.
    return { items = items, specGroup = group, reagentEconomy = reagentEconomy(book,bank) }
end

function A.CaptureLearnedSpells(previous)
    -- An unavailable slot/API during login or a spec change must leave the
    -- last successful snapshot intact. No partial table escapes this read.
    return A.Read(readBook, previous)
end
