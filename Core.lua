local _, A = ...
local refreshPending
function A.Changed()
    if refreshPending or not A.View.window or not A.View.window:IsShown() then return end
    refreshPending=true
    C_Timer.After(.1,function() refreshPending=nil;A.View:Refresh() end)
end

local function command(input)
    local value=(input or ""):match("^%s*(.-)%s*$")
    if value=="refresh" then A.CaptureCurrent();return end
    local mode,query=value:match("^(%S+)%s*(.*)$")
    local tabs={characters="roster",bags="bags",items="items",recipes="recipes",spells="spells",talents="talents",reputation="reputation",lockouts="lockouts"}
    if mode and mode:lower()=="counts" and (query=="" or query=="on" or query=="off") then
        if query~="" then A.SetCounts(query=="on") end
        print("|cff74dfffAlt Steward|r  Item counts "..(A.CountsEnabled() and "on" or "off").." · "..(A.shortCommand or "/altstew").." counts on|off")
    elseif mode and tabs[mode:lower()] then
        A.View.tab=tabs[mode:lower()];A.View.query=query;A.View.offset=0;A.View.detail=nil
        A.View:Create();A.View.search:SetText(query);A.View:Open()
    elseif value~="" and value~="help" then
        A.View.tab="items";A.View.query=value;A.View.offset=0;A.View.detail=nil
        A.View:Create();A.View.search:SetText(value);A.View:Open()
    elseif value=="help" then
        local prefix=A.shortCommand or "/altstew"
        print("|cff74dfffAlt Steward|r "..prefix.." · "..prefix.." bags|items|recipes|spells|talents <search> · "..prefix.." refresh · "..prefix.." counts on|off")
    else A.View:Toggle() end
end
SlashCmdList.ALTSTEWARD=command
SLASH_ALTSTEWARD1="/altstew"
SLASH_ALTSTEWARD2="/astew"

local events=CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN");events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
events:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_LOGIN" then
        A.Init()
        A.InstallCounts()
        local p=DaylightUI and DaylightUI.API
        if p and p.major==1 and p.For then
            local me=p.For("AltSteward")
            if me and me.RegisterCommand then me.RegisterCommand("alts",command,"Search and view Alt Steward's account roster") end
        end
        local lib=LibStub and LibStub("LibDataBroker-1.1",true)
        if lib then lib:NewDataObject("Alt Steward",{type="launcher",text="Alt Steward",label="Alt Steward",
            icon="Interface\\Icons\\INV_Misc_Book_09",OnClick=function() A.View:Toggle() end,
            OnTooltipShow=function(tip)
                tip:AddLine("Alt Steward")
                tip:AddLine(A.BothFactions() and "Showing both factions" or "Showing your faction",1,1,1)
                tip:AddLine("Click to search your characters, items, recipes, spells and talents.",1,1,1)
            end}) end
    else A.Changed() end
end)
AltSteward=A

-- BEGIN STEWARD SHORT COMMANDS 20261203
do
    local specs = {{target="ALTSTEWARD",aliases={"/as","/ast"},label="Alt Steward",fallback="/altstew",chosen=function(alias) A.shortCommand=alias end}}
    local function occupied(alias)
        local upper=alias:upper()
        for _,name in ipairs({"hash_SlashCmdList","hash_EmoteTokenList","hash_ChatTypeInfoList"}) do
            local cache=_G[name]
            if type(cache)=="table" and cache[upper]~=nil then return true end
        end
        -- Pending addon aliases and native secure/emote aliases may not yet
        -- have been imported into the client's dispatch caches.
        for name,value in pairs(_G) do
            if type(name)=="string" and (name:match("^SLASH_") or name:match("^EMOTE%d+_CMD%d+$"))
                and type(value)=="string" and not (issecretvalue and issecretvalue(value))
                and value:lower()==alias then return true end
        end
        return false
    end
    local done=false
    local function register()
        if done then return end
        done=true
        for _,spec in ipairs(specs) do
            local handler=SlashCmdList[spec.target]
            if type(handler)~="function" and type(hash_SlashCmdList)=="table" then
                handler=hash_SlashCmdList[spec.fallback:upper()]
            end
            -- An intentionally inactive companion must stay inactive.
            if type(handler)=="function" then
                local key="STEWARD_SHORT_"..spec.target
                local index,first=1,nil
                for _,alias in ipairs(spec.aliases) do
                    if not occupied(alias) then
                        _G["SLASH_"..key..index]=alias
                        first=first or alias;index=index+1
                    end
                end
                if first then
                    -- Globals precede the handler: native SlashCmdList may
                    -- import aliases immediately through its metatable.
                    SlashCmdList[key]=handler
                    if spec.chosen then spec.chosen(first) end
                elseif #spec.fallback>4 then
                    print(spec.label..": short commands are in use; use "..spec.fallback..".")
                end
            end
        end
    end
    local frame=CreateFrame("Frame")
    frame:RegisterEvent("PLAYER_LOGIN")
    frame:SetScript("OnEvent",function(self)
        self:UnregisterEvent("PLAYER_LOGIN")
        C_Timer.After(0,register)
    end)
    if IsLoggedIn and IsLoggedIn() then C_Timer.After(0,register) end
end
-- END STEWARD SHORT COMMANDS 20261203

