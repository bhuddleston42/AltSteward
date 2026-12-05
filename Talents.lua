local _, A = ...

local function activeConfig()
    local spec = C_SpecializationInfo
    local group = A.Read(spec and spec.GetActiveSpecGroup)
    if A.Number(group) and group > 0 then
        local id = A.Read(spec.GetCombatConfigIDForSpecGroup, group)
        if A.Number(id) and id > 0 then return id end
    end
    local id = A.Read(C_ClassTalents and C_ClassTalents.GetActiveConfigID)
    if A.Number(id) and id > 0 then return id end
end

local function hasPendingChanges(traits, configID)
    if traits.ConfigHasStagedChanges then
        return traits.ConfigHasStagedChanges(configID) ~= false
    end
    if traits.GetStagedChanges then
        local buys, refunds, choices = traits.GetStagedChanges(configID)
        return (buys and next(buys)) or (refunds and next(refunds)) or (choices and next(choices))
    end
end

local function learnedTalent(traits, configID, node, rank)
    -- A selection node can list the unchosen spell first.
    local entryID = node.activeEntry and node.activeEntry.entryID
    if not entryID and type(node.entryIDs) == "table" and #node.entryIDs == 1 then
        entryID = node.entryIDs[1]
    end
    if not entryID then return end
    local entry = traits.GetEntryInfo(configID, entryID)
    if not entry or not entry.definitionID then return end
    local definition = traits.GetDefinitionInfo(entry.definitionID)
    if not definition then return end
    local name = definition.overrideName
    if (type(name) ~= "string" or name == "") and definition.spellID then
        name = A.Read(C_Spell and C_Spell.GetSpellName, definition.spellID)
    end
    if type(name) ~= "string" or name == "" then return end
    return { name = name, rank = rank, maxRank = A.Number(node.maxRanks),
        nodeID = node.ID, entryID = entryID, spellID = definition.spellID }
end

local function readTree(traits, configID, treeID, snapshot)
    -- Forever has one physical class tree with display groups for its branches.
    local displays = traits.GetGroupDisplayInfoByTreeID(treeID)
    local nodes = traits.GetTreeNodes(treeID)
    if type(displays) ~= "table" or #displays == 0 or type(nodes) ~= "table" or #nodes == 0 then return end
    local groups, ordered = {}, {}
    for index, display in ipairs(displays) do
        if not A.Number(display.groupID) or type(display.displayName) ~= "string" or display.displayName == "" then return end
        local group = { treeID = treeID, groupID = display.groupID, name = display.displayName,
            order = A.Number(display.orderIndex) or index, spent = 0, talents = {} }
        groups[group.groupID] = group
        ordered[#ordered + 1] = group
    end
    table.sort(ordered, function(a, b)
        if a.order == b.order then return a.groupID < b.groupID end
        return a.order < b.order
    end)

    for _, nodeID in ipairs(nodes) do
        local node = traits.GetNodeInfo(configID, nodeID)
        if not node or node.ID ~= nodeID then return end
        local rank = A.Number(node.ranksPurchased) or A.Number(node.currentRank)
        if not rank or rank < 0 or rank ~= math.floor(rank) then return end
        if A.Number(node.activeRank) and rank > node.activeRank then return end
        if rank > 0 then
            local group
            for _, groupID in ipairs(node.groupIDs or {}) do
                group = groups[groupID]
                if group then break end
            end
            if not group then return end
            local talent = learnedTalent(traits, configID, node, rank)
            if not talent then return end
            group.talents[#group.talents + 1] = talent
            group.spent = group.spent + rank
        end
    end
    for _, group in ipairs(ordered) do
        table.sort(group.talents, function(a, b)
            if a.name == b.name then return a.nodeID < b.nodeID end
            return a.name < b.name
        end)
        group.order = nil
        snapshot.trees[#snapshot.trees + 1] = group
        snapshot.spent = snapshot.spent + group.spent
    end
    return true
end

local function capture()
    local traits, configID = C_Traits, activeConfig()
    if not traits or not configID or hasPendingChanges(traits, configID) then return end
    local config = traits.GetConfigInfo(configID)
    if not config or type(config.treeIDs) ~= "table" or #config.treeIDs == 0 then return end
    local snapshot = { configID = configID, spent = 0, trees = {} }
    for _, treeID in ipairs(config.treeIDs) do
        if not readTree(traits, configID, treeID, snapshot) then return end
    end
    return snapshot
end

function A.CaptureLearnedTalents()
    -- A failed read anywhere invalidates the whole snapshot, including its totals.
    return A.Read(capture)
end
