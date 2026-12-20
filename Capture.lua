local _, A = ...
local R, N = A.Read, A.Number
local inWorld, bankOpen, mailOpen, craftOpen, raidReady, bankReady, mailReady
local questReady
local queued, pending, generation = false, {}, 0
local events = CreateFrame("Frame")
local abilityReaders = { spells=A.CaptureLearnedSpells, talents=A.CaptureLearnedTalents }
local retryTickets = {}
local watchingPoise

local function recordAbilities(c, allowRetry)
    for key, read in pairs(abilityReaders) do
        if pending[key] then
            local snapshot = R(read, c[key])
            if snapshot then
                snapshot.at = A.Now()
                c[key] = snapshot
                retryTickets[key] = nil
            elseif allowRetry and not retryTickets[key] then
                -- A missing spellbook page or talent tree can finish loading after login.
                -- Retry once, then wait for the next native change.
                local section, ticket = key, {}
                retryTickets[section] = ticket
                C_Timer.After(2, function()
                    if inWorld and retryTickets[section] == ticket then
                        A.Schedule(section)
                    end
                end)
            end
        end
    end
end

local function current()
    if not inWorld or not A.db then return end
    local guid = R(UnitGUID, "player")
    local first, last = R(UnitName, "player")
    if type(guid) ~= "string" or not guid:match("^Player%-") or type(first) ~= "string" or first == "" then return end
    local name = first
    if R(RegionalUniqueNamesEnabled) and type(last) == "string" and last ~= "" then name = first .. " " .. last end
    local c = A.db.characters[guid]
    if type(c) ~= "table" then c = {}; A.db.characters[guid] = c end
    c.guid, c.name, A.currentGUID = guid, name, guid
    local _, class = R(UnitClass, "player")
    local _, race = R(UnitRace, "player")
    if type(class) == "string" then c.class = class end
    if type(race) == "string" then c.race = race end
    c.faction = R(UnitFactionGroup, "player") or c.faction
    c.realm = R(GetRealmName) or c.realm
    c.ruleset = A.CurrentRuleset() or c.ruleset
    local level=N(R(UnitLevel, "player"))
    if level and level>0 and (not c.level or level>=c.level) then c.level=level end
    A.ObserveGold(c)
    c.zone = R(GetRealZoneText) or c.zone
    c.hearth = R(GetBindLocation) or c.hearth
    c.observedAt = A.Now()
    local spec = R(GetSpecialization)
    local _, specName = R(GetSpecializationInfo, spec)
    if type(specName) == "string" then c.spec = specName end
    local xpMax, exhausted = N(R(UnitXPMax, "player")), R(GetXPExhaustion)
    if xpMax and xpMax > 0 and (exhausted == nil or N(exhausted)) and type(GetXPExhaustion) == "function" then
        -- pcall separately distinguishes the API's valid nil/zero from a failed read.
        local ok, value = pcall(GetXPExhaustion)
        if ok and (value == nil or N(value)) then c.restedObserved = { amount=value or 0, maximum=xpMax, at=A.Now() } end
    end
    return c
end

local function professions(c)
    if type(GetProfessions) ~= "function" or type(GetProfessionInfo) ~= "function" then return end
    local ok, p1, p2, archaeology, fishing, cooking, firstAid = pcall(GetProfessions)
    if not ok then return end
    local list, names = {}, {}
    for _, index in pairs({ p1=p1, p2=p2, archaeology=archaeology, fishing=fishing, cooking=cooking, firstAid=firstAid }) do
        local name, icon, rank, maximum, _, _, line = R(GetProfessionInfo, index)
        if type(name) ~= "string" or not N(rank) or not N(maximum) or maximum <= 0 then return end
        list[#list+1] = { name=name, icon=icon, rank=rank, maximum=maximum, line=line }
        names[#names+1] = ("%s %d/%d"):format(name,rank,maximum)
    end
    -- Empty transient responses do not erase known professions. Their existing
    -- timestamp stays visible instead of claiming a fresh successful reading.
    if #list == 0 and c.skills and #c.skills > 0 then return end
    c.skills, c.professions, c.professionsAt = list, table.concat(names, "; "), A.Now()
    c.skillsAt=c.professionsAt
end

local function containerList(ids,strict)
    if not (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemInfo) then return end
    local items, capacity, free, seen = {}, 0, 0, false
    for _, id in ipairs(ids) do
        local slots = N(R(C_Container.GetContainerNumSlots, id))
        if not slots or slots < 0 then return end
        if strict and slots == 0 then return end
        if slots > 0 then
            seen, capacity = true, capacity + slots
            local available = N(R(C_Container.GetContainerNumFreeSlots, id))
            free = free + (available or 0)
            for slot = 1, slots do
                local ok, item = pcall(C_Container.GetContainerItemInfo, id, slot)
                if not ok then return end
                if item ~= nil then
                    if type(item) ~= "table" or not N(item.itemID) or not N(item.stackCount) then return end
                    items[#items+1] = { id=item.itemID, link=item.hyperlink, count=item.stackCount,
                        icon=item.iconFileID, quality=item.quality, container=id, slot=slot }
                end
            end
        end
    end
    if not seen then return end
    return { at=A.Now(), items=items, capacity=capacity, free=free }
end

function A.CarriedBags()
    if not inWorld then return end
    local ids = {}
    for id=0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do ids[#ids+1] = id end
    return containerList(ids)
end

local function bags(c)
    local result = A.CarriedBags()
    if result then c.bags = result end
    local container = C_Container
    if not container then return end
    local inventorySlot = container.ContainerIDToInventoryID or ContainerIDToInventoryID
    if not inventorySlot or not GetInventoryItemID then return end
    local pack = N(R(container.GetContainerNumSlots, 0))
    if not pack or pack <= 0 then return end
    local constants = Constants and Constants.InventoryConstants
    local regular = constants and constants.NumBagSlots or NUM_BAG_SLOTS or 4
    local total = math.max(regular + (constants and constants.NumReagentBagSlots or 0), NUM_TOTAL_EQUIPPED_BAG_SLOTS or 0)
    local slots = {{slot=0, size=pack}}
    for bag=1,total do
        local inv = N(R(inventorySlot, bag))
        local size = N(R(container.GetContainerNumSlots, bag))
        if not inv or not size or size < 0 then return end
        local ok, id = pcall(GetInventoryItemID, "player", inv)
        if not ok or (issecretvalue and issecretvalue(id)) or (id ~= nil and not N(id)) then return end
        if id == 0 then id = nil end
        if (size > 0) ~= (id ~= nil) then return end
        local _, family = R(container.GetContainerNumFreeSlots, bag)
        family = N(family)
        local link = id and R(GetInventoryItemLink, "player", inv)
        slots[#slots+1] = {slot=bag, id=id, link=link, name=link and link:match("%[([^%]]+)%]"), size=size,
            icon=id and R(GetInventoryItemTexture,"player",inv), specialty=bag>regular or (family and family~=0) or false,
            general=bag<=regular and (size==0 or family==0)}
    end
    c.equippedBags = {at=A.Now(), slots=slots}
    A.ReconcileBagDeliveries(c)
end

local function bank(c)
    if not bankOpen or not bankReady then return end
    local kinds = Enum and Enum.BankType
    if C_Bank and kinds and C_Bank.FetchPurchasedBankTabData then
        for _, kind in ipairs({ "Character", "Account" }) do
            local bankType = kinds[kind]
            if bankType and R(C_Bank.CanViewBank, bankType) == true then
                local tabs = R(C_Bank.FetchPurchasedBankTabData, bankType)
                if type(tabs) == "table" and #tabs > 0 then
                    local ids = {}
                    for _, tab in ipairs(tabs) do if N(tab.ID) then ids[#ids+1] = tab.ID end end
                    if #ids == #tabs then
                        local result = containerList(ids,true)
                        if result then
                            if kind == "Account" then A.db.accountBank=result else c.bank=result end
                        end
                    end
                end
            end
        end
    else
        local ids = { BANK_CONTAINER or -1 }
        for id=(NUM_BAG_SLOTS or 4)+1, (NUM_BAG_SLOTS or 4)+(NUM_BANKBAGSLOTS or 7) do ids[#ids+1] = id end
        local result = containerList(ids)
        if result then c.bank=result end
    end
end

local function gear(c)
    if not (GetInventoryItemID and GetInventoryItemLink) then return end
    local items = {}
    for slot=1,19 do
        local ok, id = pcall(GetInventoryItemID, "player", slot)
        if not ok or (id~=nil and not N(id)) then return end
        if N(id) and id > 0 then items[#items+1] = { id=id, link=R(GetInventoryItemLink,"player",slot),
            count=1, icon=R(GetInventoryItemTexture,"player",slot), slot=slot } end
    end
    if #items == 0 and c.gear and #c.gear.items > 0 and not pending.equipmentChanged then return end
    c.gear={ at=A.Now(), items=items, complete=true, profile=A.CaptureEquipmentProfile() }
    A.ReconcileEquipmentDeliveries(c)
end

local function mail(c)
    if not mailOpen or not mailReady then return end
    local count, total = R(GetInboxNumItems)
    if not N(count) or (N(total) and count < total) then return end
    local items, letters, money = {}, {}, 0
    for index=1,count do
        local _, _, sender, subject, attachedMoney, _, days, attachments = R(GetInboxHeaderInfo,index)
        if not N(days) then return end
        local expires = A.Now() + days*86400
        letters[#letters+1] = { sender=sender, subject=subject, money=attachedMoney, expires=expires }
        money=money+(N(attachedMoney) or 0)
        local found=0
        for slot=1,ATTACHMENTS_MAX_RECEIVE or 16 do
            local name,id,icon,quantity,quality=R(GetInboxItem,index,slot)
            if N(id) then
                found=found+1
                if not N(quantity) then return end
                items[#items+1]={id=id,name=name,icon=icon,count=quantity,quality=quality,
                    link=R(GetInboxItemLink,index,slot),slot=slot,letter=index,expires=expires}
            end
        end
        if N(attachments) and found < attachments then return end
    end
    c.mail={at=A.Now(),items=items,letters=letters,money=money}
end

local function recipes(c)
    local T=C_TradeSkillUI
    if not craftOpen or not T or R(T.IsTradeSkillLinked) == true or R(T.IsTradeSkillGuild) == true then return end
    local info=R(T.GetBaseProfessionInfo)
    local ids=R(T.GetAllRecipeIDs)
    if type(info) ~= "table" or type(ids) ~= "table" then return end
    local line=N(info.professionID) or N(info.parentProfessionID) or N(info.skillLineID)
    if not line or type(info.professionName) ~= "string" then return end
    generation=generation+1
    local items, token, cursor={}, generation, 1
    local function batch()
        if not inWorld or not craftOpen or token ~= generation then return end
        if InCombatLockdown and InCombatLockdown() then A.Schedule("recipes");return end
        local active=R(T.GetBaseProfessionInfo)
        if type(active)~="table" or (active.professionID or active.parentProfessionID or active.skillLineID)~=line then return end
        for _=1,25 do
            local id=ids[cursor]
            if not id then
                c.recipes=c.recipes or {}
                c.recipes[line]={name=info.professionName,line=line,items=items,at=A.Now()}
                if A.Changed then A.Changed() end
                return
            end
            local recipe=R(T.GetRecipeInfo,id)
            if type(recipe)~="table" then return end -- wait for a later native update; preserve prior snapshot
            if recipe.learned == true then
                if type(recipe.name)~="string" then return end
                local cooldown=R(T.GetRecipeCooldown,id)
                local schematic=R(T.GetRecipeSchematic,id,false)
                local reagents={}
                for _, slot in ipairs(type(schematic)=="table" and schematic.reagentSlotSchematics or {}) do
                    local alternatives={}
                    for _, reagent in ipairs(slot.reagents or {}) do
                        if N(reagent.itemID) then alternatives[#alternatives+1]=reagent.itemID end
                    end
                    if #alternatives>0 and slot.required~=false and not slot.hiddenInCraftingForm
                        and (not slot.reagentType or slot.reagentType==1) and (slot.quantityRequired or 1)>0 then
                        reagents[#reagents+1]={ids=alternatives,quantity=slot.quantityRequired or 1}
                    end
                end
                local schema=type(schematic)=="table" and schematic or {}
                items[#items+1]={id=id,name=recipe.name,icon=recipe.icon,link=R(T.GetRecipeItemLink,id),
                    outputItemID=N(schema.outputItemID),minYield=N(schema.quantityMin),
                    cooldownAt=N(cooldown) and cooldown>0 and A.Now()+cooldown or nil,reagents=reagents}
            end
            cursor=cursor+1
        end
        C_Timer.After(0,batch)
    end
    batch()
end

local function reputation(c)
    local api=C_Reputation
    local count=N(R(api and api.GetNumFactions or GetNumFactions))
    if not count then return end
    local entries={}
    for _, old in ipairs(c.reputation and c.reputation.items or {}) do if old.id then entries[old.id]=old end end
    for index=1,count do
        local f=R(api and api.GetFactionDataByIndex,index)
        if type(f)=="table" and not (f.isHeader and not f.isHeaderWithRep) and N(f.factionID) then
            entries[f.factionID]={id=f.factionID,name=f.name,standing=_G["FACTION_STANDING_LABEL"..tostring(f.reaction)] or "Unknown",
                value=f.currentStanding,low=f.currentReactionThreshold,high=f.nextReactionThreshold,at=A.Now()}
        end
    end
    local items={}
    for _, f in pairs(entries) do items[#items+1]=f end
    if #items>0 then c.reputation={at=A.Now(),items=items} end
end

local function lockouts(c)
    if not raidReady then return end
    local count=N(R(GetNumSavedInstances))
    if not count then return end
    local items={}
    for index=1,count do
        local name,id,reset,difficulty,locked,extended,_,isRaid,players,diffName,bosses,done=R(GetSavedInstanceInfo,index)
        if type(name)~="string" or not N(reset) then return end
        if locked then items[#items+1]={name=name,id=id,resetAt=A.Now()+reset,difficulty=diffName,
            bosses=bosses,done=done,isRaid=isRaid,players=players,extended=extended} end
    end
    c.lockouts={at=A.Now(),items=items}
end

local function guildText(value)
    if issecretvalue and issecretvalue(value) then return end
    if type(value)=="string" and value:find("%S") then return value end
end

-- During login or a guild change the membership flag and name may arrive separately.
local confirmLeave
local function captureGuild(c)
    local member=R(IsInGuild)
    local ok,name,rank,_,realm=pcall(GetGuildInfo,"player")
    if not ok or (issecretvalue and issecretvalue(name)) then confirmLeave=nil;return end
    name,rank,realm=guildText(name),guildText(rank),guildText(realm)
    if name and member~=false then
        c.guild={member=true,name=name,rank=rank,realm=realm or c.realm,at=A.Now()}
    elseif member==false and not name then
        if confirmLeave and confirmLeave.guid==c.guid then
            if not confirmLeave.ready then return end
            c.guild={member=false,at=A.Now()}
        elseif not (type(c.guild)=="table" and c.guild.member==false) then
            local token={guid=c.guid}
            confirmLeave=token
            C_Timer.After(2,function()
                if inWorld and confirmLeave==token then token.ready=true;A.Schedule("guild") end
            end)
            return
        else
            c.guild.at=A.Now()
        end
    end
    confirmLeave=nil
end

local function flush()
    queued=false
    if not inWorld or (InCombatLockdown and InCombatLockdown()) then return end
    local c=current()
    if not c then return end
    A.CaptureProgress(c,pending.quests,questReady)
    if pending.basic then professions(c) end
    if pending.guild then captureGuild(c) end
    if pending.bags then bags(c) end
    if pending.bank then bank(c) end
    if pending.gear then gear(c) end
    if not pending.gear and c.gear and (pending.spells or pending.talents) then
        c.gear.profile=A.CaptureEquipmentProfile()
    end
    if pending.mail then mail(c) end
    if pending.recipes then recipes(c) end
    if pending.reputation then reputation(c) end
    if pending.lockouts then lockouts(c) end
    if pending.bags or pending.bank or pending.mail then A.InvalidateCounts() end
    recordAbilities(c, true)
    pending={}
    if A.Changed then A.Changed() end
end

function A.Schedule(what)
    pending[what or "basic"]=true
    if queued then return end
    queued=true
    C_Timer.After(.4,flush)
end

events:SetScript("OnEvent",function(_,event,arg)
    if event=="ADDON_LOADED" then if arg=="AltSteward" then A.Init() end;return end
    if event=="PLAYER_ENTERING_WORLD" then
        if Poise and Poise.On and watchingPoise~=Poise then
            watchingPoise=Poise
            R(Poise.On,Poise,"REFRESH",function()
                if inWorld then A.Schedule("gear") end
            end)
        end
        inWorld=true;raidReady=false;questReady=false;generation=generation+1
        A.ObserveGold()
        retryTickets={}
        A.Schedule("spells");A.Schedule("talents")
        A.Schedule("basic");A.Schedule("bags");A.Schedule("gear");A.Schedule("reputation")
        A.Schedule("guild")
        A.Schedule("quests")
        C_Timer.After(2,function() if inWorld then questReady=true;A.Schedule("basic");A.Schedule("bags");A.Schedule("guild");A.Schedule("quests");R(RequestRaidInfo) end end)
    elseif event=="PLAYER_GUILD_UPDATE" or event=="GUILD_ROSTER_UPDATE" then
        if inWorld then A.Schedule("guild") end
    elseif event=="PLAYER_LEAVING_WORLD" or event=="PLAYER_LOGOUT" then
        confirmLeave=nil
        -- Learning a spell and immediately reloading can beat the debounce timer.
        local c=inWorld and A.db and A.db.characters[A.currentGUID]
        if c and R(UnitGUID,"player")==A.currentGUID and not R(InCombatLockdown) then
            A.ObserveGold(c,true)
            A.CaptureProgress(c,pending.quests,false)
            recordAbilities(c,false)
            -- Talent data can disappear during teardown. Keep the verified
            -- in-world snapshot unless an actual change is waiting to flush.
            if c.gear and (pending.talents or pending.gear or pending.spells) then
                local profile=A.CaptureEquipmentProfile()
                if pending.spells and not pending.talents and not pending.gear and c.gear.profile then
                    c.gear.profile.trained=profile.trained
                else
                    c.gear.profile=profile
                end
            end
        end
        retryTickets={}
        pending.spells=nil;pending.talents=nil
        inWorld=false;bankOpen=false;mailOpen=false;craftOpen=false;bankReady=false;mailReady=false;generation=generation+1
    elseif event=="PLAYER_MONEY" then
        if inWorld then
            -- Capture a genuine zero before logout can beat the delayed scan.
            local c=A.db and A.db.characters[R(UnitGUID,"player")]
            if R(InCombatLockdown) then c=nil end
            A.ObserveGold(c)
            A.Schedule("basic")
        end
    elseif event=="PLAYER_REGEN_ENABLED" then A.Schedule("basic")
    elseif event=="QUEST_LOG_UPDATE" or event=="QUEST_ACCEPTED" or event=="QUEST_TURNED_IN" or event=="QUEST_REMOVED" then
        if inWorld then questReady=true;A.Schedule("quests") end
    elseif event=="SPELLS_CHANGED" or event=="LEARNED_SPELL_IN_TAB" or event=="LEARNED_SPELL_IN_SKILL_LINE" then
        retryTickets.spells=nil;A.Schedule("spells")
    elseif event=="PLAYER_TALENT_UPDATE" or event=="CHARACTER_POINTS_CHANGED" or event=="TRAIT_CONFIG_UPDATED"
        or event=="ACTIVE_TALENT_GROUP_CHANGED" or event=="TRAIT_NODE_CHANGED" or event=="PLAYER_LEVEL_UP" then
        retryTickets={};A.Schedule("talents");A.Schedule("spells")
        if event=="PLAYER_LEVEL_UP" then A.Schedule("basic") end
    elseif event=="BANKFRAME_OPENED" then bankOpen=true;bankReady=false;A.Schedule("bank")
    elseif event=="BANKFRAME_CLOSED" then bankOpen=false
    elseif event=="MAIL_SHOW" then mailOpen=true;mailReady=false;A.Schedule("mail")
    elseif event=="MAIL_CLOSED" then mailOpen=false
    elseif event=="MAIL_INBOX_UPDATE" then mailReady=true;A.Schedule("mail")
    elseif event=="TRADE_SKILL_SHOW" then craftOpen=true;generation=generation+1;A.Schedule("recipes");A.Schedule("basic")
    elseif event=="TRADE_SKILL_CLOSE" then craftOpen=false;generation=generation+1
    elseif event=="TRADE_SKILL_LIST_UPDATE" or event=="TRADE_SKILL_DATA_SOURCE_CHANGED" then generation=generation+1;A.Schedule("recipes")
    elseif event=="UPDATE_INSTANCE_INFO" then raidReady=true;A.Schedule("lockouts")
    elseif event=="UPDATE_FACTION" then A.Schedule("reputation")
    elseif event=="PLAYER_EQUIPMENT_CHANGED" then pending.equipmentChanged=true;A.Schedule("gear");A.Schedule("bags")
    elseif event=="BAG_UPDATE_DELAYED" or event=="PLAYERBANKSLOTS_CHANGED" or event=="BANK_TABS_CHANGED" then
        if bankOpen then bankReady=true end;A.Schedule("bags");A.Schedule("bank")
    elseif event=="SKILL_LINES_CHANGED" then pending.skillsChanged=true;A.Schedule("basic")
    else A.Schedule("basic") end
end)
for _, event in ipairs({"ADDON_LOADED","PLAYER_ENTERING_WORLD","PLAYER_LEAVING_WORLD","PLAYER_LOGOUT","PLAYER_REGEN_ENABLED",
    "SPELLS_CHANGED","LEARNED_SPELL_IN_TAB","LEARNED_SPELL_IN_SKILL_LINE","PLAYER_TALENT_UPDATE","CHARACTER_POINTS_CHANGED","TRAIT_CONFIG_UPDATED",
    "TRAIT_NODE_CHANGED","ACTIVE_TALENT_GROUP_CHANGED",
    "PLAYER_GUILD_UPDATE","GUILD_ROSTER_UPDATE",
    "PLAYER_LEVEL_UP","PLAYER_MONEY","ZONE_CHANGED_NEW_AREA","ZONE_CHANGED","ZONE_CHANGED_INDOORS",
    "QUEST_LOG_UPDATE","QUEST_ACCEPTED","QUEST_TURNED_IN","QUEST_REMOVED",
    "PLAYER_XP_UPDATE","UPDATE_EXHAUSTION","PLAYER_UPDATE_RESTING","PLAYER_EQUIPMENT_CHANGED","SKILL_LINES_CHANGED",
    "BAG_UPDATE_DELAYED","PLAYERBANKSLOTS_CHANGED","BANK_TABS_CHANGED","BANKFRAME_OPENED","BANKFRAME_CLOSED",
    "MAIL_SHOW","MAIL_CLOSED","MAIL_INBOX_UPDATE","TRADE_SKILL_SHOW","TRADE_SKILL_CLOSE","TRADE_SKILL_LIST_UPDATE",
    "TRADE_SKILL_DATA_SOURCE_CHANGED","UPDATE_FACTION","UPDATE_INSTANCE_INFO"}) do pcall(events.RegisterEvent,events,event) end
A.CaptureCurrent=function()
    retryTickets={}
    for _, key in ipairs({"basic","guild","bags","gear","bank","mail","recipes","reputation","lockouts","spells","talents","quests"}) do A.Schedule(key) end
end
