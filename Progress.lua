local _, A = ...
local R, N = A.Read, A.Number

local function text(value)
    if issecretvalue and issecretvalue(value) then return end
    if type(value)=="string" and value:find("%S") then return value end
end

local function positive(value)
    value=N(value)
    if value and value>0 and value%1==0 then return value end
end

local function location()
    local zone=text(R(GetRealZoneText))
    if not zone then return end
    local subzone=text(R(GetSubZoneText))
    local map=C_Map
    local mapID=positive(R(map and map.GetBestMapForUnit,"player"))
    local point=mapID and R(map.GetPlayerMapPosition,mapID,"player")
    local x,y
    if type(point)=="table" then x,y=R(point.GetXY,point) end
    x,y=N(x),N(y)
    if not (x and y and x>=0 and x<=1 and y>=0 and y<=1 and (x>0 or y>0)) then x,y=nil,nil end
    return {zone=zone,subzone=subzone~=zone and subzone or nil,mapID=mapID,x=x,y=y,at=A.Now()}
end

local function questObjectives(log,id)
    if type(log.GetQuestObjectives)~="function" then return nil,true end
    local rows=R(log.GetQuestObjectives,id)
    if type(rows)~="table" then return nil,false end
    local objectives={}
    for _, objective in ipairs(rows) do
        local label=text(objective.text)
        if not label then return nil,false end
        objectives[#objectives+1]={text=label,type=text(objective.type),finished=objective.finished==true,
            fulfilled=N(objective.numFulfilled),required=N(objective.numRequired)}
    end
    return objectives,true
end

local function quests(allowEmpty)
    local log=C_QuestLog
    if not log then return end
    local entries,total=R(log.GetNumQuestLogEntries)
    entries,total=N(entries),N(total)
    if not (entries and entries>=0 and entries%1==0 and entries<=500) then return end
    local items,seen,partial={},{},false
    for i=1,entries do
        local entry=R(log.GetInfo,i)
        if type(entry)~="table" then return end
        if not entry.isHeader then
            local id,title=positive(entry.questID),text(entry.title)
            if not (id and title) then return end
            if not seen[id] then
                seen[id]=true
                local objectives,ok=questObjectives(log,id)
                if not ok then partial=true end
                local state=R(log.IsComplete,id)
                items[#items+1]={id=id,title=title,level=N(entry.level),
                    complete=state==true or state==1 or entry.isComplete==true or entry.isComplete==1,
                    failed=entry.isFailed==true or entry.isComplete==-1,objectives=objectives}
            end
        end
    end
    if total and total>#items then partial=true end
    if #items==0 and (not allowEmpty or partial) then return end
    return {items=items,at=A.Now(),partial=partial or nil}
end

local function questIDs(elements,field)
    local ids,seen={},{}
    for _, element in ipairs(type(elements)=="table" and elements or {}) do
        local id=type(element)=="table" and positive(element[field])
        if id and not seen[id] then ids[#ids+1]=id;seen[id]=true end
    end
    return ids
end

local function restedXP()
    local rxp=RXP
    local guide=type(rxp)=="table" and rxp.currentGuide
    if type(guide)~="table" then return end
    local name=text(guide.name)
    local number,id=R(rxp.GetGuideProgress)
    number=positive(number)
    local step=number and type(guide.steps)=="table" and guide.steps[number]
    if not (name and type(step)=="table") then return end
    return {name=name,key=text(guide.key),step=number,stepID=positive(step.stepId) or positive(id),
        questIDs=questIDs(step.elements,"questId")}
end

local function zygor()
    local z=ZygorGuidesViewer
    local guide=type(z)=="table" and z.CurrentGuide
    if type(guide)~="table" then return end
    local name=text(guide.title_short) or text(guide.title) or text(z.CurrentGuideName)
    local number=positive(z.CurrentStepNum)
    if not (name and number and type(z.CurrentStep)=="table") then return end
    return {name=name,key=text(guide.title) or text(z.CurrentGuideName),step=number,
        questIDs=questIDs(z.CurrentStep.goals,"questid")}
end

function A.CaptureProgress(c, readQuests, allowEmpty)
    local place=R(location)
    if place then c.location=place end
    if readQuests then
        local journal=R(quests,allowEmpty)
        if journal and (not journal.partial or not c.quests or c.quests.partial) then c.quests=journal end
    end
    local rxp,z=R(restedXP),R(zygor)
    c.guides={at=A.Now(),rxp=rxp,zygor=z}
end

function A.LocationLabel(place)
    if not place or not place.zone then return "Location not recorded" end
    local label=place.subzone and (place.subzone..", "..place.zone) or place.zone
    if N(place.x) and N(place.y) then label=label..(" · %.1f, %.1f"):format(place.x*100,place.y*100) end
    return label
end

function A.AddProgressRows(rows,c,query)
    local place=c.location or (c.zone and {zone=c.zone,at=c.observedAt})
    local label=A.LocationLabel(place)
    if A.Match(query,c.name,"location",label) then
        rows[#rows+1]={kind="mapLocation",character=c,snapshot=place,title=label,sub=c.name.." · Last seen"}
    end
    for _,provider in ipairs({"rxp","zygor"}) do
        local guide=c.guides and c.guides[provider]
        local engine=provider=="rxp" and "RestedXP" or "Zygor"
        if guide and A.Match(query,c.name,engine,guide.name,guide.step) then
            rows[#rows+1]={kind="guide",character=c,snapshot=c.guides,guide=guide,place=provider,title=guide.name,
                engine=engine,sub=c.name.." · "..engine.." · Step "..guide.step}
        end
    end
    local journal=c.quests
    if not journal or #journal.items==0 then
        local status=journal and "No quests recorded in log" or "Quest log not recorded"
        if A.Match(query,c.name,"quest",status) then
            rows[#rows+1]={kind="questStatus",character=c,snapshot=journal,title=status,sub=c.name}
        end
    else
        for _,quest in ipairs(journal.items) do
            if A.Match(query,c.name,quest.title,quest.id) then
                local status=quest.failed and "Failed" or quest.complete and "Ready to turn in" or "In progress"
                rows[#rows+1]={kind="quest",character=c,snapshot=journal,quest=quest,title=quest.title,status=status,
                    sub=c.name.." · "..status}
            end
        end
    end
end
