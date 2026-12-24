local _, A = ...
local R, N = A.Read, A.Number
local slots = {
    INVTYPE_HEAD={1}, INVTYPE_NECK={2}, INVTYPE_SHOULDER={3}, INVTYPE_BODY={4}, INVTYPE_CHEST={5},
    INVTYPE_ROBE={5}, INVTYPE_WAIST={6}, INVTYPE_LEGS={7}, INVTYPE_FEET={8}, INVTYPE_WRIST={9},
    INVTYPE_HAND={10}, INVTYPE_FINGER={11,12}, INVTYPE_TRINKET={13,14}, INVTYPE_CLOAK={15},
    INVTYPE_WEAPONMAINHAND={16}, INVTYPE_2HWEAPON={16}, INVTYPE_WEAPON={16,17}, INVTYPE_SHIELD={17},
    INVTYPE_HOLDABLE={17}, INVTYPE_WEAPONOFFHAND={17}, INVTYPE_RANGED={18}, INVTYPE_THROWN={18},
    INVTYPE_RANGEDRIGHT={18}, INVTYPE_RELIC={18}, INVTYPE_TABARD={19}
}
local slotNames = {"Head","Neck","Shoulders","Shirt","Chest","Waist","Legs","Feet","Wrists",
    "Hands","Ring 1","Ring 2","Trinket 1","Trinket 2","Back","Main hand","Off hand","Ranged / relic","Tabard"}
local weaponSkill = {[0]=196,[1]=197,[2]=264,[3]=266,[4]=198,[5]=199,[6]=200,[7]=201,
    [8]=202,[10]=227,[13]=15590,[15]=1180,[16]=2567,[18]=5011,[19]=5009}
local armorMax = {WARRIOR=4,PALADIN=4,HUNTER=3,SHAMAN=3,ROGUE=2,DRUID=2,MAGE=1,PRIEST=1,WARLOCK=1}
local relicClass = {[7]="PALADIN",[8]="DRUID",[9]="SHAMAN"}
local manaClass = {PALADIN=true,HUNTER=true,SHAMAN=true,DRUID=true,MAGE=true,PRIEST=true,WARLOCK=true}
local meleeClass = {WARRIOR=true,PALADIN=true,HUNTER=true,SHAMAN=true,ROGUE=true,DRUID=true}

-- Poise's Main() can also be a leveling default or the first tied tree.
-- Require a unique, positive lead and agreement with the live main scale.
local function clearTree(p,main)
    local id=C_ClassTalents.GetActiveConfigID()
    local tree=C_Traits.GetConfigInfo(id).treeIDs[1]
    local groups,ids=C_Traits.GetGroupDisplayInfoByTreeID(tree),{}
    for i,g in ipairs(groups) do ids[i]=g.groupID end
    if #ids<3 then return false end
    local points={}
    local currencies=C_Traits.GetGroupCurrencyInfo(id,ids)
    for _,g in ipairs(currencies) do
        local n=N(g.currencyInfos[1].spent)
        if not n or n<0 or points[g.traitNodeGroupID] then return false end
        points[g.traitNodeGroupID]=n
    end
    -- Forever can omit branches with no purchases. Only accept omissions
    -- confirmed by a complete, unstaged read of the same talent configuration.
    if #currencies<#ids then
        local snapshot=A.CaptureLearnedTalents()
        if not snapshot or snapshot.configID~=id then return false end
        for _,branch in ipairs(snapshot.trees) do
            if branch.treeID==tree then
                if (points[branch.groupID] or 0)~=branch.spent then return false end
                points[branch.groupID]=branch.spent
            end
        end
    end
    local most,index=0
    for i,key in ipairs(ids) do
        local n=points[key]
        if not n then return false end
        if n>most then most,index=n,i elseif n==most then index=nil end
    end
    if not index or most==0 then return false end
    local name=p.Lower(groups[index].displayName)
    local found
    for _,s in ipairs(p.Scales:List()) do
        if (s.match and name:find(s.match,1,true)) or (s.localMatch and name:find(s.localMatch,1,true)) then
            if found then return false end
            found=s
        end
    end
    -- Poise defaults Feral to Cat, but Bear uses the same talent tree.
    return not (p.class=="DRUID" and main.key=="FERAL_CAT")
        and ((found and found==main) or (not found and main.tab==index))
end

local function numericCopy(t)
    local out={}
    for k,v in pairs(t) do
        if type(k)~="string" or not N(v) then return end
        out[k]=v
    end
    return out
end

local function overrides(p,class,key)
    return (p.db.weights[class] or {})[key] or {}
end

local function capturePoise(p)
    if not (p and p.ready and p.version) then return end
    local guid,level=UnitGUID("player"),N(UnitLevel("player"))
    local _,class=UnitClass("player")
    local main=p.Scales:Main()
    if not guid or not level or level<1 or class~=p.class or p.db.chars[guid]~=p.char
        or main.key=="NONE" or p.Scales:Active()~=main then return end
    local choice=p.char.scale
    if choice=="auto" then
        if not R(clearTree,p,main) then return nil,"Choose a main scale in Poise" end
    elseif choice~=main.key then return end
    -- These already include this character's talents, level and custom edits.
    local weights=numericCopy(p.Scales:Weights())
    local custom=numericCopy(overrides(p,class,main.key))
    if not weights or not next(weights) or not custom then return end
    return {guid=guid,class=class,level=level,key=main.key,name=main.name,choice=choice,
        version=p.version,revision=p.defaultsRevision,weights=weights,custom=custom}
end

local function currentPoise(c,s,p)
    if not (p and p.ready and p.Stats and p.Stats.Get and p.Scales and p.Scales.Score
        and s and s.guid==c.guid and s.class==c.class and s.level==c.level
        and s.version==p.version and s.revision==p.defaultsRevision and next(s.weights)) then return end
    local owner=p.db.chars[c.guid]
    if not owner or owner.class~=c.class or owner.scale~=s.choice then return end
    local live=overrides(p,c.class,s.key)
    for k,v in pairs(live) do if s.custom[k]~=v then return end end
    for k,v in pairs(s.custom) do if live[k]~=v then return end end
    return s
end

function A.EquipmentAdviceLabel(c)
    local profile=c.gear and c.gear.profile or {}
    local s=R(currentPoise,c,profile.poise,Poise)
    if s then return "Gear · Poise · "..s.name end
    if profile.scale and R(PawnIsReady) and PawnCommon and PawnCommon.Scales and PawnCommon.Scales[profile.scale] then
        return "Gear · Pawn · "..profile.scale
    end
    if Poise then return profile.poiseHint or "Gear · Log in with Poise to refresh" end
    return "Gear · Basic stat comparison"
end

-- One visible scale records an unambiguous player choice. Pawn's scoring API can
-- evaluate that same scale for its owner without selecting it on the sender.
function A.CaptureEquipmentProfile()
    local profile = {trained={}}
    local book = C_SpellBook and C_SpellBook.IsSpellKnown
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
    for _, spell in pairs(weaponSkill) do
        if R(book,spell,bank) or R(IsPlayerSpell,spell) then profile.trained[spell]=true end
    end
    if R(book,674,bank) or R(IsPlayerSpell,674) then profile.trained[674]=true end
    if R(PawnIsReady) == true then
        local scales=R(PawnGetAllScalesEx)
        for _, scale in ipairs(type(scales)=="table" and scales or {}) do
            if scale.IsVisible then
                if profile.scale then profile.scale=nil; break end
                profile.scale=scale.Name
            end
        end
    end
    profile.poise,profile.poiseHint=R(capturePoise,Poise)
    return profile
end

local function activeLetters(c)
    local letters = A.db.equipmentDeliveries and A.db.equipmentDeliveries[c.guid]
    local reserved = {}
    for _, letter in ipairs(letters or {}) do
        if A.Now() - letter.sentAt < 30*86400 then
            reserved[letter.slot]=true
            if letter.uniqueKey then reserved[letter.uniqueKey]=true end
            if letter.blocksOffHand then reserved[17]=true end
            if letter.blocksMainHand then reserved[16]=true end
        end
    end
    return reserved
end

function A.ReconcileEquipmentDeliveries(c)
    local all=A.db.equipmentDeliveries
    local letters=all and all[c.guid]
    if not letters then return end
    local now=A.Now()
    for i=#letters,1,-1 do
        local letter=letters[i]
        local fulfilled=false
        for _, gear in ipairs(c.gear.items) do
            if gear.slot==letter.slot and gear.id==letter.itemID then fulfilled=true; break end
        end
        if fulfilled or now-letter.sentAt>=30*86400 then table.remove(letters,i) end
    end
    if #letters==0 then all[c.guid]=nil end
end

function A.RecordEquipmentUpgradeDelivery(u)
    if type(u)~="table" or u.kind~="equipment" or not A.db or not slotNames[u.slot]
        or not N(u.itemID) or not N(u.at) or type(u.signature)~="string" then return false end
    for _,c in ipairs(A.MailRecipients()) do
        if c.guid==u.guid and c.name==u.name then
            local all=A.db.equipmentDeliveries or {}
            A.db.equipmentDeliveries=all
            local letters=all[c.guid] or {}
            for _, letter in ipairs(letters) do if letter.signature==u.signature then return true end end
            letters[#letters+1]={signature=u.signature,itemID=u.itemID,slot=u.slot,sentAt=A.Now(),
                uniqueKey=u.uniqueKey,blocksOffHand=u.blocksOffHand,blocksMainHand=u.blocksMainHand}
            all[c.guid]=letters
            return true
        end
    end
    return false
end

-- Per scan, retain decoded item facts once per exact link across the whole roster.
-- A fresh scan naturally picks up newly cached data, changed scales or equipment.
function A.EquipmentUpgradeRecipients()
    local out={facts={},scores={}}
    for _,c in ipairs(A.MailRecipients()) do
        local gear=c.gear
        if armorMax[c.class] and N(c.level) and type(gear)=="table" and N(gear.at)
            and type(gear.items)=="table" and (#gear.items>0 or gear.complete) then
            local r={character=c,worn={},owned={},trained={},ownershipKnown=true,reserved=activeLetters(c)}
            for _,v in ipairs(gear.items) do r.worn[v.slot]=v end
            for _,v in ipairs(c.spells and c.spells.items or {}) do if v.id then r.trained[v.id]=true end end
            for k in pairs(gear.profile and gear.profile.trained or {}) do r.trained[k]=true end
            for _,place in ipairs({"bags","bank","mail"}) do
                local inventory=A.Inventory(c,place)
                if not inventory or not N(inventory.at) then r.ownershipKnown=false
                elseif place=="bags" then r.carried=inventory.items end
                for _,v in ipairs(inventory and inventory.items or {}) do if v.id then r.owned[v.id]=true end end
            end
            out[#out+1]=r
        end
    end
    return out
end

local function formatPattern(fmt)
    return (fmt:gsub("%%[%d]+%$","%%"):gsub("([%(%)%.%+%-%*%?%[%]%^%$])","%%%1")
        :gsub("%%s","(.+)"):gsub("%%d","(%%d+)"))
end
local patterns={}
local function match(line,fmt)
    if type(fmt)~="string" or fmt=="" then return end
    if not patterns[fmt] then patterns[fmt]="^"..formatPattern(fmt).."$" end
    return line:match(patterns[fmt])
end
local function begins(text,prefix)
    return type(prefix)=="string" and prefix~="" and text:sub(1,#prefix)==prefix
end
local function facts(link, cache)
    if type(link)~="string" then return end
    if cache[link]~=nil then return cache[link] end
    cache[link]=false
    local name,_,_,_,level,_,_,_,loc,_,_,classID,sub=R(C_Item and C_Item.GetItemInfo or GetItemInfo,link)
    if not name or not slots[loc] or not N(level) or not N(sub) then return end
    local id=tonumber(link:match("item:(%d+)"))
    local tip=R(C_TooltipInfo and C_TooltipInfo.GetHyperlink,link) or R(C_TooltipInfo and C_TooltipInfo.GetItemByID,id)
    if not id or not tip or not tip.lines or not tip.lines[1] then return end
    local unique,category,_,categoryID=R(C_Item and C_Item.GetItemUniquenessByID,id)
    local f={name=name,id=id,link=link,level=level,loc=loc,classID=classID,sub=sub}
    local stats=R(C_Item and C_Item.GetItemStats or GetItemStats,link)
    if type(stats)=="table" then
        f.stats={}
        for k,v in pairs(stats) do if not N(v) then return end; f.stats[k]=v end
    end
    if categoryID and categoryID>0 then f.uniqueKey="category:"..categoryID
    elseif category and category~="" then f.restricted=true
    elseif unique then f.uniqueKey="item:"..id end
    for _,line in ipairs(tip.lines) do
        if (issecretvalue and issecretvalue(line.leftText)) or
            (RETRIEVING_ITEM_INFO and line.leftText==RETRIEVING_ITEM_INFO) then return end
        local s=type(line.leftText)=="string" and line.leftText:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","") or ""
        local classes=match(s,ITEM_CLASSES_ALLOWED or "Classes: %s")
        if classes then f.classes=classes
        elseif match(s,ITEM_MIN_LEVEL or "Requires Level %d") then -- already enforced using GetItemInfo
        elseif match(s,ITEM_RACES_ALLOWED or "Races: %s") or match(s,ITEM_REQ_SKILL or "Requires %s")
            or match(s,ITEM_MIN_SKILL) or match(s,ITEM_REQ_REPUTATION) or match(s,ITEM_REQ_SPECIALIZATION)
            or match(s,ITEM_REQ_ARENA_RATING) then f.restricted=true end
        if begins(s,ITEM_UNIQUE_EQUIPPABLE or "Unique-Equipped") then
            f.equippedLimit=true
            if not f.uniqueKey and s~=(ITEM_UNIQUE_EQUIPPABLE or "Unique-Equipped") then f.restricted=true end
            f.uniqueKey=f.uniqueKey or "item:"..id
        elseif begins(s,ITEM_UNIQUE or "Unique") then f.uniqueKey=f.uniqueKey or "item:"..id end
        if classID==2 and f.stats and not f.stats.ITEM_MOD_DAMAGE_PER_SECOND_SHORT then
            -- The native DPS line already accounts for weapon speed. Restrict
            -- parsing to the client's translated DPS template.
            local template=DPS_TEMPLATE or "(%s damage per second)"
            local numeric=template:gsub("%%[%d]+%$","%%"):gsub("%%[%.%d]*[fdg]","%%s")
            local value=match(s,numeric)
            if value then f.stats.ITEM_MOD_DAMAGE_PER_SECOND_SHORT=tonumber((value:gsub(",","."))) end
        end
        if begins(s,ITEM_SPELL_TRIGGER_ONUSE or "Use:") or begins(s,ITEM_SPELL_TRIGGER_ONEQUIP or "Equip:")
            or begins(s,ITEM_SPELL_TRIGGER_ONPROC or "Chance on hit:") or match(s,ITEM_SET_NAME)
            or match(s,ITEM_SET_BONUS) or match(s,ITEM_SET_BONUS_GRAY) then
            f.effects=f.effects or {}; f.effects[s]=true
        end
    end
    cache[link]=f
    return f
end

local function withinLimit(r,f,slot)
    if f.uniqueKey then
        if r.reserved[f.uniqueKey] or (not f.equippedLimit and not r.ownershipKnown) then return false end
        for wornSlot,v in pairs(r.worn) do
            if v.id==f.id then return false end
            if f.uniqueKey:match("^category:") then
                local unique,_,_,category=R(C_Item and C_Item.GetItemUniquenessByID,v.id)
                if unique==nil or (category and f.uniqueKey=="category:"..category and
                    (not f.equippedLimit or wornSlot~=slot)) then return false end
            end
        end
        if not f.equippedLimit and f.uniqueKey:match("^category:") then
            for id in pairs(r.owned) do
                local unique,_,_,category=R(C_Item and C_Item.GetItemUniquenessByID,id)
                if unique==nil or category and f.uniqueKey=="category:"..category then return false end
            end
        end
    end
    return true
end

local function canEquip(r,f,alreadyCarried)
    local c=r.character
    if f.level>c.level or f.restricted or (not alreadyCarried and r.owned[f.id]) then return false end
    if f.classes then
        local found=false
        for name in f.classes:gmatch("[^,]+") do
            name=name:match("^%s*(.-)%s*$")
            if name==(LOCALIZED_CLASS_NAMES_MALE or {})[c.class] or name==(LOCALIZED_CLASS_NAMES_FEMALE or {})[c.class] then found=true end
        end
        if not found then return false end
    end
    if f.classID==2 then
        if r.trained[weaponSkill[f.sub]] then return true end
        -- Older snapshots can prove training from an equipped weapon.
        for slot=16,18 do
            local v=r.worn[slot]
            if v then
                local _,_,_,_,_,cid,sub=R(C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant,v.link or v.id)
                if cid==2 and sub==f.sub then return true end
            end
        end
        return false
    end
    if f.classID~=4 then return false end
    if f.loc=="INVTYPE_CLOAK" or f.sub==0 then return true end
    if f.sub==6 then return c.class=="WARRIOR" or c.class=="PALADIN" or c.class=="SHAMAN" end
    if f.sub>=7 then return relicClass[f.sub]==c.class end
    local max=armorMax[c.class]
    return f.sub<=max-(max>=3 and c.level<40 and 1 or 0)
end

local function pawnScore(f,scale,pool)
    if not scale or not (PawnCommon and PawnCommon.Scales and PawnCommon.Scales[scale]) or R(PawnIsReady)~=true then return end
    local group=pool.scores[scale] or {}
    pool.scores[scale]=group
    if group[f.link]==nil then
        local item=R(PawnGetItemData,f.link)
        group[f.link]=item and N(R(PawnGetSingleValueFromItem,item,scale)) or false
    end
    return group[f.link] or nil
end

-- Without a reliable scale, accept only improvements that give up no
-- measured stat, and require the positive difference to benefit this class.
local function useful(stat,c,loc)
    if stat=="ITEM_MOD_INTELLECT_SHORT" or stat=="ITEM_MOD_SPIRIT_SHORT" or stat=="ITEM_MOD_SPELL_POWER_SHORT"
        then return manaClass[c.class] end
    if stat=="ITEM_MOD_AGILITY_SHORT" or stat=="ITEM_MOD_STRENGTH_SHORT" or stat=="ITEM_MOD_ATTACK_POWER_SHORT"
        then return meleeClass[c.class] end
    if stat=="ITEM_MOD_DAMAGE_PER_SECOND_SHORT" then
        return meleeClass[c.class] or loc=="INVTYPE_RANGEDRIGHT"
    end
    return stat=="ITEM_MOD_STAMINA_SHORT" or stat=="RESISTANCE0_NAME" or stat=="ITEM_MOD_ARMOR_SHORT"
end

local function keepsEffects(f,old)
    for effect in pairs(old and old.effects or {}) do
        if not f.effects or not f.effects[effect] then return false end
    end
    return true
end

-- Score only the parts of Poise's calculation that are independent of the
-- current player's hands, set bonuses and hit cap. Never switch active scales.
local function poiseScore(f,s,hand)
    local info=Poise.Stats:Get(f.link)
    if not info or info.id~=f.id or info.equipLoc~=f.loc or type(info.stats)~="table"
        or info.set or info.setLoading or info.skills or info.meleeDamage or info.rangedDamage
        or info.stats.HIT or next(info.unread or {}) then return end
    if f.classID==2 then
        if not N(info.dps) or not N(info.speed) or not N(info.hit) then return end
    elseif not next(info.stats) then return end
    for _,v in pairs(info.stats) do if not N(v) then return end end
    -- Reject a partially loaded tooltip, even if it already contains armor.
    for k,v in pairs(f.stats or {}) do
        local stat=k:match("^ITEM_MOD_(%u+)_SHORT$")
        if (stat=="STAMINA" or stat=="AGILITY" or stat=="INTELLECT" or stat=="STRENGTH" or stat=="SPIRIT")
            and info.stats[stat]~=v then return end
    end
    local context={Weights=function() return s.weights end}
    return N(Poise.Scales.Score(context,info,hand))
end

local function compare(f,old,other,c,pool,slot)
    if not keepsEffects(f,old) or not keepsEffects(f,other) then return end
    local profile=c.gear.profile or {}
    local s=R(currentPoise,c,profile.poise,Poise)
    local label=s and ("Poise "..s.name) or "Pawn"
    local function value(item,hand)
        if not item then return 0 end
        if s then return R(poiseScore,item,s,hand) end
        return pawnScore(item,profile.scale,pool)
    end
    local hand=slot==17 and "off" or "main"
    local score=value(f,hand)
    if score~=nil then
        if score<=0 then return end
        local was,also=value(old,hand),value(other,"off")
        if old and (not was or was<=0) or other and (not also or also<=0) then return end
        if score<=was+also then return end
        return (score-was-also)/math.max(1,was+also),("%s +%.1f"):format(label,score-was-also)
    end
    if other then return end -- two slots require comparable scores
    if old and (old.classID~=f.classID or (old.loc=="INVTYPE_2HWEAPON")~=(f.loc=="INVTYPE_2HWEAPON")
        or (old.loc=="INVTYPE_SHIELD")~=(f.loc=="INVTYPE_SHIELD")) then return end
    if type(f.stats)~="table" or old and type(old.stats)~="table" then return end
    if f.classID==2 and (not N(f.stats.ITEM_MOD_DAMAGE_PER_SECOND_SHORT) or old and
        not N(old.stats.ITEM_MOD_DAMAGE_PER_SECOND_SHORT)) then return end
    if old and not next(old.stats) then return end
    local before=old and old.stats or {}
    for stat,v in pairs(before) do
        if not N(v) or (f.stats[stat] or 0)<v then return end
    end
    local gain=0
    for stat,v in pairs(f.stats) do
        if N(v) and useful(stat,c,f.loc) then gain=gain+math.max(0,v-(before[stat] or 0)) end
    end
    if gain>0 then
        local baseline=0
        for stat,v in pairs(before) do if useful(stat,c,f.loc) then baseline=baseline+math.max(0,v) end end
        return gain/math.max(1,baseline),old and "Improves stats" or "Fills empty slot"
    end
    if not old and f.effects and (f.loc=="INVTYPE_TRINKET" or f.loc=="INVTYPE_RELIC") then return 1,"Fills empty slot" end
end

-- Compare a proposed single-slot armor upgrade with wearable alternatives
-- still in the recipient's bags. Never substitute a bag item into the worn
-- snapshot. Hands, rings and trinkets need a joint loadout comparison.
local function betterInBags(r,f,old,pool,slot)
    if not r.carried or f.classID~=4 or slot>=16 or #slots[f.loc]~=1 then return false end
    if not r.carriedBySlot then
        local index={}
        for _,v in ipairs(r.carried) do
            if type(v.link)=="string" then
                local id,_,_,loc=R(C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant,v.link)
                local group=slots[loc]
                if id==v.id and group and #group==1 then
                    local key=group[1]
                    index[key]=index[key] or {}
                    index[key][v.link]=true
                end
            end
        end
        r.carriedBySlot=index
    end
    for link in pairs(r.carriedBySlot[slot] or {}) do
        local held=facts(link,pool.facts)
        if held and held.classID==4 and not held.uniqueKey and canEquip(r,held,true)
            and compare(held,f,nil,r.character,pool,slot)
            and compare(held,old,nil,r.character,pool,slot) then return true end
    end
    return false
end

function A.EquipmentUpgradeSlots(item, pool)
    local link=type(item)=="table" and item.link or item
    pool=pool or A.EquipmentUpgradeRecipients()
    local out={}
    local f=facts(link,pool.facts)
    if not f then return out end
    for _,r in ipairs(pool) do
        if canEquip(r,f) then
            local c=r.character
            for _,slot in ipairs(slots[f.loc]) do
                local worn=r.worn[slot]
                local old=worn and facts(worn.link,pool.facts)
                local main=slot==17 and r.worn[16]
                local mainFacts=main and facts(main.link,pool.facts)
                local twoHand=f.loc=="INVTYPE_2HWEAPON" or slot==16 and old and old.loc=="INVTYPE_2HWEAPON"
                local off=twoHand and r.worn[17]
                local other=off and facts(off.link,pool.facts)
                local eligible=not r.reserved[slot] and not (twoHand and r.reserved[17]) and withinLimit(r,f,slot) and
                    (worn and old or not worn and c.gear.complete) and (not off or other) and
                    (not twoHand or c.gear.complete or old and old.loc=="INVTYPE_2HWEAPON" or off) and
                    (slot~=17 or (not main or mainFacts and mainFacts.loc~="INVTYPE_2HWEAPON")) and
                    (slot~=17 or f.classID~=2 or r.trained[674] or old and old.classID==2)
                if eligible then
                    local gain,reason=compare(f,old,other,c,pool,slot)
                    if gain and not betterInBags(r,f,old,pool,slot) then
                        local previous=old and old.link
                        out[#out+1]={kind="equipment",guid=c.guid,name=c.name,slot=slot,slotName=slotNames[slot],
                            at=c.gear.at,itemID=f.id,itemLink=link,previousLink=previous,level=c.level,gain=gain,
                            uniqueKey=f.uniqueKey,blocksOffHand=twoHand or nil,reason=reason.." · "..slotNames[slot],
                            signature=table.concat({c.guid,c.name,slot,link,previous or "",other and other.link or "",
                                c.gear.profile and c.gear.profile.scale or "",f.uniqueKey or "",tostring(gain),reason},"\030")}
                    end
                end
            end
        end
    end
    table.sort(out,function(a,b)
        if (a.previousLink==nil)~=(b.previousLink==nil) then return a.previousLink==nil end
        if a.gain~=b.gain then return a.gain>b.gain end
        if a.name~=b.name then return a.name<b.name end
        return a.slot<b.slot
    end)
    return out
end
