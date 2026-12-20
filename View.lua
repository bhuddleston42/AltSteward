local _, A = ...
local V = { tab="roster", query="", location="all", offset=0, pool={}, labels={} }
A.View = V
local unpack = unpack or table.unpack
local sizes={tiny=10,small=12,body=13,head=15,title=20}
local tabs={"roster","progress","bags","items","recipes","spells","talents","reputation","lockouts"}
local titles={roster="Characters",progress="Progress",bags="Bags",items="Items",recipes="Crafting",spells="Spells",talents="Talents",reputation="Reputation",lockouts="Lockouts"}
local locations={all="All locations",bags="Bags",bank="Bank",gear="Equipped",mail="Mailbox",["account bank"]="Account bank"}

local function api()
    local p=DaylightUI and DaylightUI.API
    if p and p.major==1 and (p.minor or 0)>=18 then return p end
end
local function forgePalette()
    local m=ForeverForge and ForeverForge.Media
    if m and m.Palette then
        local ok,p=pcall(m.Palette,m,m.look)
        if ok and type(p)=="table" then return p end
    end
end
local function colors()
    local p=api()
    if p then return p.Colors() end
    local f=forgePalette() or {}
    return {TITLE=f.accent or {1,.82,.3},VALUE=f.textBright or {1,1,1},TEXT=f.text or {.86,.86,.84},
        LABEL=f.textDim or {.74,.7,.6},OFF={.55,.55,.55},GOOD={.35,.9,.55},WARN={1,.68,.24}}
end
local function tint(text,key) text:SetTextColor(unpack(colors()[key] or colors().TEXT)) end
local function skin(frame,window)
    local p=api()
    if p then p.Skin(frame,{window=window,bgAlpha=window and .96 or .55,noBevel=not window});return end
    local m=ForeverForge and ForeverForge.Media
    if window and m and m.CreatePanel then
        m:CreatePanel(frame,"hud",nil,m.look)
        local f=forgePalette() or {}
        local bg=f.panelBottom or f.panel or {.04,.045,.055}
        if m.SetPanelFillColor then m:SetPanelFillColor(frame,{bg[1],bg[2],bg[3],.97},true) end
        -- Some Forge looks draw only the HUD trim. Keep an opaque reading
        -- surface underneath the native artwork in those looks as well.
        if not frame.altFill then
            frame.altFill=frame:CreateTexture(nil,"BACKGROUND",nil,-8)
            frame.altFill:SetPoint("TOPLEFT",2,-2);frame.altFill:SetPoint("BOTTOMRIGHT",-2,2)
        end
        frame.altFill:SetColorTexture(.035,.04,.05,.97)
        return
    end
    if not frame.SetBackdrop then return end
    local f=forgePalette() or {}
    local bg=f.panel or {.055,.065,.08,.97}
    local edge=f.divider or f.accent or {.45,.37,.2,1}
    frame:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1,
        insets={left=1,right=1,top=1,bottom=1}})
    frame:SetBackdropColor(bg[1],bg[2],bg[3],window and .96 or .7)
    frame:SetBackdropBorderColor(edge[1],edge[2],edge[3],window and .9 or .3)
end
local function text(parent,size,key)
    local p=api()
    local f=p and p.Text(parent,size) or parent:CreateFontString(nil,"OVERLAY")
    if not p then
        local m=ForeverForge and ForeverForge.Media
        local font=m and m.FontFor and m:FontFor("body") or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
        f:SetFont(font,sizes[size] or 13,"")
    end
    f:SetJustifyH("LEFT");tint(f,key or "TEXT")
    V.labels[#V.labels+1]={font=f,key=key or "TEXT"}
    return f
end
local function button(parent,label,width,fn)
    local p=api()
    local b=p and p.Button(parent,"",28) or CreateFrame("Button",nil,parent,"BackdropTemplate")
    b:SetSize(width,28)
    b.caption=text(b,"body","VALUE");b.caption:SetPoint("CENTER");b.caption:SetText(label)
    if not p then
        skin(b)
        local over=b:CreateTexture(nil,"HIGHLIGHT");over:SetAllPoints();over:SetColorTexture(1,1,1,.08)
    end
    b:SetScript("OnClick",fn)
    b.SetLabel=function(self,value) if self.caption then self.caption:SetText(value) else self:SetText(value) end end
    return b
end

local function tip(owner,item)
    GameTooltip:SetOwner(owner,"ANCHOR_RIGHT")
    local ok
    if type(item.link)=="string" then ok=pcall(GameTooltip.SetHyperlink,GameTooltip,item.link) end
    if not ok and item.id and GameTooltip.SetItemByID then pcall(GameTooltip.SetItemByID,GameTooltip,item.id) end
    GameTooltip:Show()
end
local function menu(owner,keys,values,current,pick)
    local p=api()
    if p then p.Menu(owner,keys,values,current,pick,230);return end
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(owner,function(_,root)
            for _,key in ipairs(keys) do
                local value=key
                root:CreateRadio(values[key],function() return current==value end,function() pick(value) end)
            end
        end)
    end
end

function V:SelectCharacter(guid)
    self.character=guid
    self.offset=0;self.detail=nil
    self:Refresh()
end

local function stat(self,label,value,kind)
    local i=#self.stats+1
    local line=self.statPool[i]
    if not line then
        line={label=text(self.detailPanel,"small","LABEL"),value=text(self.detailPanel,"body","VALUE")}
        line.hit=CreateFrame("Frame",nil,self.detailPanel);line.hit:EnableMouse(true)
        line.hit:SetAllPoints(line.value)
        line.hit:SetScript("OnEnter",function(b)
            GameTooltip:SetOwner(b,"ANCHOR_RIGHT");GameTooltip:AddLine(line.label:GetText())
            GameTooltip:AddLine(line.value:GetText(),1,1,1,true);GameTooltip:Show()
        end)
        line.hit:SetScript("OnLeave",function() GameTooltip:Hide() end)
        self.statPool[i]=line
    end
    local step=self.detail and self.detail.kind=="character" and 32 or 43
    line.label:ClearAllPoints();line.label:SetPoint("TOPLEFT",16,-68-(i-1)*step)
    line.label:SetText(label);line.label:Show()
    line.value:ClearAllPoints();line.value:SetPoint("TOPLEFT",16,-85-(i-1)*step);line.value:SetWidth(self.detailPanel:GetWidth()-32)
    local wrap=label=="Reagents" or label=="Objectives"
    line.value:SetText(value or "Not recorded");line.value:SetWordWrap(wrap);line.value:SetJustifyV("TOP");tint(line.value,kind or "VALUE");line.value:Show()
    line.value:SetHeight(wrap and (label=="Objectives" and 252 or 120) or (step==32 and 18 or 22))
    line.hit:Show()
    self.stats[i]=line
end

-- Review in the existing detail pane. Keep the draft across bag refreshes
-- for the same recipe, but never carry it to a different crafter.
local function reviewOrder(p)
    if p.editing or not p.key then return end
    local mail=MailStewardOrderAPI
    local amount=p.quantity:GetText()
    local n=amount:match("^%d+$") and tonumber(amount)
    local review,why
    if p.done then
        review=p.review
    elseif mail and mail.ReviewCraftOrder and mail.PlaceCraftOrder then
        review,why=mail.ReviewCraftOrder(p.guid,p.spell,n)
    else
        why="Enable or update Mail Steward to place orders."
    end
    local lines=review and review.lines or {}
    -- Changing the amount or receiving new supplies needs a fresh opt-in.
    if p.send:GetChecked() and not p.done then
        local prior=p.review
        if not review or not prior or prior.quantity~=n or #prior.lines~=#lines then
            p.send:SetChecked(false)
        else
            for i,m in ipairs(lines) do
                local old=prior.lines[i]
                if old.itemID~=m.itemID or old.send~=m.send then p.send:SetChecked(false);break end
            end
        end
    end
    p.review=review
    local pages=math.max(1,math.ceil(#lines/3))
    p.page=math.min(p.page,pages)
    p.previous:SetShown(p.page>1)
    p.next:SetShown(p.page<pages)
    p.heading:SetText(pages>1 and ("Materials  "..p.page.." / "..pages) or "Materials")
    p.heading:SetShown(review~=nil and #lines>0)
    local supply=review and review.sendCount>0 or false
    if not supply then p.send:SetChecked(false) end
    p.send:SetShown(supply)
    if not p.done then p.place:SetLabel(review and "Place order" or "Retry") end
    for i,line in ipairs(p.rows) do
        local m=lines[(p.page-1)*3+i]
        line.name:SetShown(m~=nil)
        line.info:SetShown(m~=nil)
        if m then
            line.name:SetText(m.name.." × "..m.need)
            local verb=p.send:GetChecked() and "Send " or "Can send "
            line.info:SetText(("Covered %d  ·  %s%d"):format(math.min(m.need,m.have),verb,m.send))
            tint(line.info,m.send>0 and "GOOD" or "LABEL")
        end
    end
    if p.done then return end
    local hint=why
    if review then
        if review.crafts==0 then hint="No crafting needed. The last bag or bank check showed enough finished items."
        elseif review.manual then hint="Some materials need a manual check. Only listed items can be requested."
        else
            hint=(review.estimated and "Estimated at one item per craft. " or "").."Covered includes recorded stock and open orders."
        end
        if supply and p.send:GetChecked() then hint=hint.." Review and send at a mailbox." end
    end
    p.status:ClearAllPoints()
    p.status:SetPoint("TOPLEFT",2,#lines==0 and -46 or -231)
    p.status:SetText(hint or "")
    tint(p.status,review and "LABEL" or "WARN")
end

local function orderPanel(self)
    if self.orderPanel then return self.orderPanel end
    local p=CreateFrame("Frame",nil,self.detailPanel)
    self.orderPanel=p
    p:Hide()
    p:SetPoint("TOPLEFT",14,-65)
    p:SetPoint("BOTTOMRIGHT",-14,12)
    local function caption(value,y,style)
        local f=text(p,"body",style or "LABEL")
        f:SetPoint("TOPLEFT",2,-y);f:SetWidth(276);f:SetText(value)
        return f
    end
    p.amount=caption("Items to order",7)
    local ui=api()
    local input=ui and ui.Input(p,{onChange=function() reviewOrder(p) end})
        or CreateFrame("EditBox",nil,p,"InputBoxTemplate")
    p.quantity=input
    input:SetSize(72,28);input:SetPoint("TOPRIGHT",-4,0)
    input:SetAutoFocus(false);input:SetNumeric(true);input:SetMaxLetters(3)
    if not ui then input:SetScript("OnTextChanged",function() reviewOrder(p) end) end
    input:SetScript("OnEnterPressed",function(b) b:ClearFocus();reviewOrder(p) end)
    input:SetScript("OnEscapePressed",function(b) b:ClearFocus() end)
    p.heading=caption("Materials",46,"TITLE")
    p.previous=button(p,"‹",28,function() p.page=math.max(1,p.page-1);reviewOrder(p) end)
    p.next=button(p,"›",28,function() p.page=p.page+1;reviewOrder(p) end)
    p.previous:SetPoint("TOPRIGHT",-36,-38);p.next:SetPoint("TOPRIGHT",0,-38)
    p.rows={}
    for i=1,3 do
        local y=72+(i-1)*42
        local line={name=caption("",y,"VALUE"),info=caption("",y+17)}
        line.name:SetWordWrap(false);line.info:SetWordWrap(false)
        p.rows[i]=line
    end
    p.send=CreateFrame("CheckButton",nil,p,"UICheckButtonTemplate")
    p.send:SetPoint("TOPLEFT",0,-200);p.send:SetSize(24,24)
    local label=text(p.send,"body","VALUE")
    label:SetPoint("LEFT",p.send,"RIGHT",2,0);label:SetText("Send materials from my bags")
    p.send:SetHitRectInsets(0,-210,0,0)
    p.send:SetScript("OnClick",function() reviewOrder(p) end)
    p.status=caption("",231);p.status:SetWordWrap(true);p.status:SetHeight(78);p.status:SetJustifyV("TOP")
    p.back=button(p,"Back",102,function()
        p.key=false;p:Hide();self:Details(self.detail)
    end)
    p.back:SetPoint("BOTTOMLEFT")
    p.place=button(p,"Place order",166,function()
        local mail=MailStewardOrderAPI
        if p.done then if mail and mail.ShowMyOrders then mail.ShowMyOrders() end;return end
        if not p.review or not mail or not mail.PlaceCraftOrder then reviewOrder(p);return end
        local send=p.send:GetChecked()==true
        local ok,message=mail.PlaceCraftOrder(p.review,send)
        if ok then
            p.done=true
            input:ClearFocus();input:Hide()
            p.amount:SetText("Ordered  × "..p.review.quantity)
            p.send:Disable()
            p.place:SetLabel("My orders")
            if send then message=message.." Open Fill orders at a mailbox to send materials." end
        else
            reviewOrder(p)
        end
        p.status:SetText(message);tint(p.status,ok and "GOOD" or "WARN")
    end)
    p.place:SetPoint("BOTTOMRIGHT")
    return p
end

local function startOrder(self,row)
    local p=orderPanel(self)
    p.key,p.guid,p.spell=A.RowKey(row),row.character.guid,row.recipe.id
    p.page,p.done,p.editing=1,false,true
    p.send:Enable();p.send:SetChecked(false)
    p.amount:SetText("Items to order")
    p.quantity:Show();p.quantity:SetText("1")
    p.editing=false
    self:Details(row)
end

function V:Details(row)
    self.detail=row;self.stats={}
    for _,line in ipairs(self.statPool) do line.label:Hide();line.value:Hide();line.hit:Hide() end
    for _,icon in ipairs(self.gearPool) do icon:Hide() end
    self.browse:Hide();self.craft:Hide();self.hideCharacter:Hide();self.gearAdvice:Hide()
    self.detailTitle:SetWidth(278)
    self.browse:SetLabel("Browse items");self.craft:SetLabel("Recipes")
    local order=self.orderPanel
    if order and (not row or order.key~=A.RowKey(row)) then order.key=false;order:Hide() end
    if not row then
        self.detailTitle:SetText("Your account, at a glance")
        self.detailSub:SetText("Choose a character or result")
        stat(self,"Capture", "Each character records data while played.")
        stat(self,"Bank & mailbox", "Visit once on each character to record them.")
        stat(self,"Recipes", "Open each profession to save recipes.")
        stat(self,"Freshness", "Every section shows when it was recorded.")
        return
    end
    local c=row.character
    self.detailTitle:SetText(row.title)
    self.detailSub:SetText(c and c.name or "Shared storage")
    if row.kind=="character" then
        if c.guid~=A.Read(UnitGUID,"player") then
            self.detailTitle:SetWidth(175)
            self.hideCharacter:Show()
        end
        self.detailSub:SetText((c.faction or "Unknown faction").." · "..(c.spec or c.class or ""))
        local key,name,rank,at=A.GuildInfo(c)
        local guildValue=key=="unknown" and "Not recorded" or key=="unguilded" and name or name.." · "..(rank or "Rank unknown")
        stat(self,at and "Guild · "..A.Age(at) or "Guild",guildValue)
        stat(self,"Gold",A.Money(c.money))
        local r=c.rest
        local rest=r and r.balance or c.restedObserved and ("%.1f%% of a level · last observed"):format(c.restedObserved.amount/c.restedObserved.maximum*100)
        stat(self,"Rested XP",rest or "Not recorded")
        stat(self,"Professions",c.professions~="" and c.professions or "None recorded")
        stat(self,"Last seen",(c.location and A.LocationLabel(c.location) or c.zone or "Unknown location").." · "..A.Age(c.location and c.location.at or c.observedAt))
        stat(self,"Bank / mailbox",A.Age(A.Inventory(c,"bank") and A.Inventory(c,"bank").at).." / "..A.Age(c.mail and c.mail.at))
        self.browse:Show();self.craft:Show()
        self.browse:SetScript("OnClick",function() self.tab="items";self.location="all";self.search:SetText("");self:SelectCharacter(c.guid) end)
        self.craft:SetScript("OnClick",function() self.tab="recipes";self.search:SetText("");self:SelectCharacter(c.guid) end)
        self.gearAdvice:SetText(A.EquipmentAdviceLabel(c))
        self.gearAdvice:Show()
        local gear=A.Inventory(c,"gear")
        for i,item in ipairs(gear and gear.items or {}) do
            local icon=self.gearPool[i]
            if not icon then
                icon=CreateFrame("Button",nil,self.detailPanel,"BackdropTemplate");icon:SetSize(33,33);skin(icon)
                icon.texture=icon:CreateTexture(nil,"ARTWORK");icon.texture:SetPoint("TOPLEFT",2,-2);icon.texture:SetPoint("BOTTOMRIGHT",-2,2)
                self.gearPool[i]=icon
            end
            icon:SetPoint("TOPLEFT",16+((i-1)%7)*37,-280-math.floor((i-1)/7)*34)
            icon.texture:SetTexture(item.icon or 134400);icon.texture:SetTexCoord(.07,.93,.07,.93)
            icon:SetScript("OnEnter",function(b) tip(b,item) end);icon:SetScript("OnLeave",function() GameTooltip:Hide() end)
            icon:Show()
        end
    elseif row.kind=="mapLocation" then
        local place=row.snapshot
        stat(self,"Zone",place and place.zone)
        stat(self,"Subzone",place and place.subzone)
        stat(self,"Map coordinates",place and place.x and place.y and ("%.1f, %.1f"):format(place.x*100,place.y*100))
        stat(self,"Recorded",A.Age(place and place.at))
    elseif row.kind=="guide" then
        stat(self,"Guide",row.engine)
        stat(self,"Step",tostring(row.guide.step))
        stat(self,"Recorded",A.Age(row.snapshot.at))
        local ids=row.guide.questIDs or {}
        if #ids>0 then stat(self,"Quest IDs",table.concat(ids,", ")) end
    elseif row.kind=="quest" then
        stat(self,"Status",row.status)
        stat(self,"Quest ID",tostring(row.quest.id))
        stat(self,"Recorded",A.Age(row.snapshot.at)..(row.snapshot.partial and " · Partial log" or ""))
        local lines={}
        for _, objective in ipairs(row.quest.objectives or {}) do
            lines[#lines+1]=(objective.finished and "✓ " or "• ")..objective.text
        end
        if #lines>0 then stat(self,"Objectives",table.concat(lines,"\n")) end
    elseif row.kind=="questStatus" then
        stat(self,"Recorded",A.Age(row.snapshot and row.snapshot.at))
    elseif row.kind=="bag" then
        local bag=row.item
        stat(self,"Bag type",row.usage)
        stat(self,"Capacity",bag.size==0 and "Empty" or bag.size.." slots")
        if bag.slot>0 and not row.snapshot.provider then stat(self,"Equipped slot",tostring(bag.slot)) end
        stat(self,"Recorded",A.Age(row.snapshot.at))
        if row.snapshot.provider then stat(self,"Source",row.snapshot.provider.." · sizes only") end
    elseif row.kind=="item" then
        local item=row.item
        stat(self,"Location",row.place..(item.slot and (" · slot "..item.slot) or ""))
        stat(self,"Stack",tostring(item.count or 1))
        stat(self,"Recorded",A.Age(row.snapshot.at))
        if item.expires then stat(self,"Mail expires",item.expires>A.Now() and A.Duration(item.expires-A.Now()) or "Expired · last recorded contents","WARN") end
        stat(self,"Item ID",tostring(item.id or "Unknown"))
    elseif row.kind=="profession" then
        stat(self,"Skill",tostring(row.skill.rank).." / "..tostring(row.skill.maximum))
        stat(self,"Recorded",A.Age(row.snapshot.at))
        local snapshot=c.recipes and c.recipes[row.skill.line]
        stat(self,"Learned recipes",snapshot and tostring(#snapshot.items).." recorded" or "Open this profession once to record recipes.")
        self.craft:Show();self.craft:SetScript("OnClick",function()
            self.tab="recipes";self.query=row.skill.name;self.search:SetText(self.query);self:SelectCharacter(c.guid)
        end)
    elseif row.kind=="recipe" then
        if order and order.key and order.key==A.RowKey(row) then
            self.detailSub:SetText("Order from "..c.name)
            order:Show();reviewOrder(order)
            return
        end
        if c.guid~=A.Read(UnitGUID,"player") then
            self.craft:SetLabel("Order item")
            self.craft:SetScript("OnClick",function() startOrder(self,row) end)
            self.craft:Show()
        end
        local mail=MailStewardOrderAPI
        if mail and mail.ShowMyOrders then
            self.browse:SetLabel("My orders")
            self.browse:SetScript("OnClick",mail.ShowMyOrders)
            self.browse:Show()
        end
        stat(self,"Profession",row.snapshot.name)
        stat(self,"Learned recipe",tostring(row.recipe.id))
        stat(self,"Cooldown",row.recipe.cooldownAt and A.Duration(row.recipe.cooldownAt-A.Now()) or "No recorded cooldown")
        stat(self,"Recorded",A.Age(row.snapshot.at))
        local lines={}
        for _,slot in ipairs(row.recipe.reagents or {}) do
            local options={}
            for _,id in ipairs(slot.ids) do options[#options+1]=A.ItemName({id=id}) end
            lines[#lines+1]=table.concat(options," / ").." ×"..slot.quantity
        end
        stat(self,"Reagents",#lines>0 and table.concat(lines,"\n") or "Not recorded")
    elseif row.kind=="spell" then
        stat(self,"Spellbook",row.spell.line)
        if row.spell.rankText or row.spell.rank then stat(self,"Learned rank",row.spell.rankText or tostring(row.spell.rank)) end
        if row.spell.passive then stat(self,"Type","Passive") end
        stat(self,"Recorded",A.Age(row.snapshot.at))
    elseif row.kind=="talent" then
        stat(self,"Talent tree",row.tree.name)
        local talent=row.talent
        stat(self,"Learned rank",tostring(talent.rank)..(talent.maxRank and " / "..talent.maxRank or ""))
        stat(self,"Points in tree",tostring(row.tree.spent))
        stat(self,"Recorded",A.Age(row.snapshot.at))
    elseif row.kind=="reputation" then
        local f=row.faction
        stat(self,"Standing",f.standing)
        if f.value and f.low and f.high then stat(self,"Progress",(f.value-f.low).." / "..(f.high-f.low)) end
        stat(self,"Recorded",A.Age(f.at or row.snapshot.at))
    elseif row.kind=="lockout" then
        stat(self,"Difficulty",row.lock.difficulty)
        stat(self,"Progress",tostring(row.lock.done or "?").." / "..tostring(row.lock.bosses or "?").." bosses")
        stat(self,"Resets",A.Duration(row.lock.resetAt-A.Now()))
        stat(self,"Recorded",A.Age(row.snapshot.at))
    end
end

function V:PaintRows()
    if not self.window then return end
    for i,b in ipairs(self.pool) do
        local row=self.rows and self.rows[self.offset+i]
        if row then
            b.row=row;b.title:SetText(row.title);b.sub:SetText(row.sub)
            local item=row.item or row.recipe or row.spell or row.talent
            local spellID=row.spell and row.spell.id or row.talent and row.talent.spellID
            local texture=item and item.icon or spellID and A.Read(C_Spell and C_Spell.GetSpellTexture,spellID)
            if row.kind=="bag" and not texture then
                texture=item.size==0 and "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag"
                    or item.id and A.Read(C_Item and C_Item.GetItemIconByID,item.id)
            end
            b.icon:SetTexture(texture or "Interface\\Icons\\INV_Misc_GroupLooking")
            b.icon:SetTexCoord(.07,.93,.07,.93)
            local c=row.character
            if c and (row.kind=="character" or (row.kind=="bag" and not texture)) then
                local coords=CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[c.class]
                if coords then b.icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES");b.icon:SetTexCoord(unpack(coords)) end
            end
            if row.kind=="character" and c then
                local label=row.guildKey:match("^guild:") and "<"..row.guildLabel..">" or row.guildLabel
                b.title:SetText(row.title.."  |cffb8b8b8"..label.."|r")
                local p=api();local color=RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class]
                if p and p.ClassColor then b.title:SetTextColor(p.ClassColor(c.class))
                elseif color then b.title:SetTextColor(color.r,color.g,color.b) else tint(b.title,"VALUE") end
                b.right:SetText(A.Money(c.money))
            else tint(b.title,"VALUE");b.right:SetText(row.snapshot and A.Age(row.snapshot.at) or "") end
            b:Show()
        else b:Hide() end
    end
    local last=math.min(#self.rows,self.offset+#self.pool)
    self.count:SetText(#self.rows==0 and "No matching records" or ((self.offset+1).."–"..last.." of "..#self.rows))
    self.previous:SetEnabled(self.offset>0);self.next:SetEnabled(last<#self.rows)
end

function V:Refresh()
    if not self.window or not self.window:IsShown() then return end
    local characters,hidden=A.VisibleCharacters()
    self.characters,self.hidden=characters,hidden
    local selected
    local money=0
    for _,c in ipairs(characters) do
        money=money+(c.money or 0)
        if c.guid==self.character then selected=c end
    end
    if self.character and not selected then self.character=nil;self.detail=nil;self.offset=0 end
    local rows=A.Query(self.tab,self.query,self.character,characters)
    self.guildButton:SetShown(self.tab=="roster")
    if self.tab=="roster" then
        local keys,labels=A.GuildOptions(characters)
        self.guildKeys,self.guildLabels=keys,labels
        if not labels[self.guild] then self.guild="all" end
        self.guildButton:SetLabel(labels[self.guild])
        if self.guild~="all" then
            local filtered={}
            for _,row in ipairs(rows) do
                if row.guildKey==self.guild then filtered[#filtered+1]=row end
            end
            rows=filtered
        end
    end
    if self.tab=="items" and self.location~="all" then
        local filtered={};for _,row in ipairs(rows) do if row.place==self.location then filtered[#filtered+1]=row end end;rows=filtered
    end
    self.rows=rows
    if self.offset>=#rows then self.offset=0 end
    self.summary:SetText(#characters.." recorded characters · "..A.Money(money))
    self.bothFactions:SetChecked(A.BothFactions())
    self.filter:SetLabel(selected and selected.name or "All characters")
    self.locationButton:SetLabel(locations[self.location]);self.locationButton:SetShown(self.tab=="items")
    self.restoreCharacter:SetShown(self.tab=="roster" and next(hidden)~=nil)
    for key,b in pairs(self.tabs) do if b.Pick then b.Pick(key==self.tab) end end
    self:PaintRows()
    local key=A.RowKey(self.detail)
    local selectedRow
    if key then for _,row in ipairs(rows) do if A.RowKey(row)==key then selectedRow=row;break end end end
    self:Details(selectedRow)
    self.empty:SetShown(#rows==0)
    self.empty:SetText(self.tab=="talents" and selected and selected.talents and selected.talents.spent==0 and "No talent points spent." or
        (self.tab=="spells" or self.tab=="talents") and "No matching records. Each character records learned abilities when played." or
        self.tab=="bags" and "No matching bags. Equipped bags are recorded when each character is played." or
        self.tab=="roster" and "No characters match this search." or
        "No matching records yet.\nBanks and mailboxes are recorded when visited; recipes when their profession opens.")
end

function V:SetWindowFocus(front)
    local f=self.window
    if not f or not f:IsShown() then return end
    -- Bag Steward windows occupy HIGH. Separate strata keep every nested
    -- button, font and Daylight shell on the same side of the other window.
    local strata=front and "DIALOG" or "MEDIUM"
    if f:GetFrameStrata()~=strata then f:SetFrameStrata(strata) end
end

local function focusMouseWindow()
    local foci=GetMouseFoci and GetMouseFoci()
    local hit=foci and foci[1] or (GetMouseFocus and GetMouseFocus())
    while hit and hit~=UIParent do
        if hit.IsForbidden and hit:IsForbidden() then return end
        if hit==V.window then V:SetWindowFocus(true);return end
        if hit.bagStewardWindow==true then V:SetWindowFocus(false);return end
        hit=hit.GetParent and hit:GetParent()
    end
end

function V:Create()
    if self.window then return end
    local p=api()
    local f=CreateFrame("Frame","AltStewardWindow",UIParent,"BackdropTemplate")
    self.window=f
    f:SetSize(math.min(1080,UIParent:GetWidth()-50),650)
    local position=A.db.options.position
    if type(position)=="table" and type(position[1])=="string" and A.Number(position[2]) and A.Number(position[3]) then
        f:SetPoint(position[1],UIParent,position[1],position[2],position[3])
    else f:SetPoint("CENTER") end
    f:SetFrameStrata("DIALOG");f:SetToplevel(true);f:SetClampedToScreen(true);f:SetMovable(true);f:EnableMouse(true)
    f:RegisterForDrag("LeftButton");f:SetScript("OnDragStart",function(self) self:StartMoving() end)
    f:SetScript("OnDragStop",function(self) self:StopMovingOrSizing();local point,_,_,x,y=self:GetPoint();A.db.options.position={point,x,y} end)
    skin(f,true)
    self.title=text(f,"title","TITLE");self.title:SetPoint("TOPLEFT",22,-20);self.title:SetText("Alt Steward")
    self.summary=text(f,"small","LABEL");self.summary:SetPoint("TOPLEFT",23,-48)
    local close=p and p.Close(f,function() f:Hide() end) or button(f,"×",28,function() f:Hide() end)
    close:SetPoint("TOPRIGHT",-12,-12)
    self.countToggle=button(f,A.CountsEnabled() and "Tooltip counts on" or "Tooltip counts off",150,function()
        A.SetCounts(not A.CountsEnabled())
    end)
    self.countToggle:SetPoint("TOPRIGHT",-54,-16)
    if A.ShowProfiles then
        local profiles=button(f,"Profiles",104,A.ShowProfiles)
        profiles:SetPoint("TOPRIGHT",-399,-16)
    end
    local both=CreateFrame("CheckButton",nil,f,"UICheckButtonTemplate")
    self.bothFactions=both
    both:SetSize(24,24);both:SetPoint("TOPRIGHT",-160,-47)
    local label=text(both,"body","VALUE")
    label:SetPoint("LEFT",both,"RIGHT",3,0);label:SetText("Both factions")
    both:SetHitRectInsets(0,-105,0,0)
    both:SetScript("OnClick",function(b) A.SetBothFactions(b:GetChecked()) end)
    local x=22
    self.tabs={}
    local tabWidth=math.min(110,math.floor((f:GetWidth()-44-(#tabs-1)*8)/#tabs))
    for _,key in ipairs(tabs) do
        local b=p and p.Tab(f,titles[key]) or button(f,titles[key],tabWidth,function() end)
        b:SetSize(tabWidth,28);b:SetPoint("TOPLEFT",x,-79);x=x+tabWidth+8;self.tabs[key]=b
        b:SetScript("OnClick",function() self.tab=key;self.offset=0;self.detail=nil;self:Refresh() end)
    end
    local input
    local function searchChanged(value)
        self.query=value;self.offset=0;self.detail=nil
        self.searchGeneration=(self.searchGeneration or 0)+1
        local token=self.searchGeneration
        C_Timer.After(.12,function() if token==self.searchGeneration then self:Refresh() end end)
    end
    if p then input=p.Input(f,{search=true,hint="Search this tab…",onChange=searchChanged})
    else
        input=CreateFrame("EditBox",nil,f,"InputBoxTemplate");input:SetAutoFocus(false);input:SetHeight(28)
        input:SetScript("OnTextChanged",function(b) searchChanged(b:GetText()) end)
    end
    input:SetPoint("TOPLEFT",24,-118);input:SetPoint("TOPRIGHT",-400,-118)
    input:SetScript("OnEscapePressed",function(b) b:ClearFocus() end);self.search=input
    self.filter=button(f,"All characters",180,function(b)
        local keys,values={"all"},{all="All characters"}
        for _,c in ipairs(self.characters) do keys[#keys+1]=c.guid;values[c.guid]=c.name end
        menu(b,keys,values,self.character or "all",function(key) self:SelectCharacter(key~="all" and key or nil) end)
    end);self.filter:SetPoint("TOPRIGHT",-202,-118)
    self.locationButton=button(f,"All locations",175,function(b)
        menu(b,{"all","bags","bank","gear","mail","account bank"},locations,self.location,function(key)
            self.location=key;self.offset=0;self.detail=nil;self:Refresh() end)
    end);self.locationButton:SetPoint("TOPRIGHT",-22,-118)
    self.restoreCharacter=button(f,"Restore character…",175,function(owner)
        local keys,values,counts={},{},{}
        for guid,label in pairs(self.hidden) do
            keys[#keys+1]=guid;values[guid]=label;counts[label]=(counts[label] or 0)+1
        end
        table.sort(keys,function(a,b)
            if values[a]==values[b] then return a<b end
            return values[a]<values[b]
        end)
        for _,guid in ipairs(keys) do
            if counts[values[guid]]>1 then
                values[guid]=values[guid].." · "..guid
            end
        end
        menu(owner,keys,values,nil,function(guid) A.SetCharacterHidden(guid,false) end)
    end);self.restoreCharacter:SetPoint("TOPRIGHT",-214,-16)
    self.guildButton=button(f,"All guilds",175,function(owner)
        menu(owner,self.guildKeys,self.guildLabels,self.guild,function(key)
            self.guild=key;self.offset=0;self.detail=nil;self:Refresh()
        end)
    end)
    self.guildButton:SetPoint("TOPRIGHT",-22,-118)
    self.guildButton.caption:SetWidth(163);self.guildButton.caption:SetJustifyH("CENTER")
    self.guildButton.caption:SetWordWrap(false)
    self.list=CreateFrame("Frame",nil,f);self.list:SetPoint("TOPLEFT",22,-164);self.list:SetPoint("BOTTOMRIGHT",-350,60)
    self.list:EnableMouseWheel(true);self.list:SetScript("OnMouseWheel",function(_,delta)
        self.offset=math.max(0,math.min(math.max(0,#self.rows-#self.pool),self.offset-delta*3));self:PaintRows() end)
    for i=1,9 do
        local b=CreateFrame("Button",nil,self.list,"BackdropTemplate");b:SetHeight(43)
        b:SetPoint("TOPLEFT",0,-(i-1)*47);b:SetPoint("TOPRIGHT",0,-(i-1)*47);skin(b)
        local hover=b:CreateTexture(nil,"HIGHLIGHT");hover:SetAllPoints();hover:SetColorTexture(1,1,1,.06)
        b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetSize(30,30);b.icon:SetPoint("LEFT",7,0)
        b.title=text(b,"body","VALUE");b.title:SetPoint("TOPLEFT",46,-6);b.title:SetPoint("TOPRIGHT",-124,-6);b.title:SetWordWrap(false)
        b.sub=text(b,"small","LABEL");b.sub:SetPoint("BOTTOMLEFT",46,5);b.sub:SetPoint("BOTTOMRIGHT",-8,5)
        b.right=text(b,"small","LABEL");b.right:SetPoint("TOPRIGHT",-9,-7)
        b:SetScript("OnClick",function(self) V:Details(self.row) end)
        b:SetScript("OnEnter",function(self)
            local item=self.row and self.row.item
            if item and (item.id or item.link) then tip(self,item) end
        end)
        b:SetScript("OnLeave",function() GameTooltip:Hide() end)
        self.pool[i]=b
    end
    self.empty=text(self.list,"body","LABEL");self.empty:SetPoint("TOPLEFT",20,-35);self.empty:SetPoint("TOPRIGHT",-20,-35)
    self.detailPanel=CreateFrame("Frame",nil,f,"BackdropTemplate");self.detailPanel:SetWidth(310)
    self.detailPanel:SetPoint("TOPRIGHT",-22,-164);self.detailPanel:SetPoint("BOTTOMRIGHT",-22,60);skin(self.detailPanel)
    self.detailTitle=text(self.detailPanel,"head","TITLE");self.detailTitle:SetPoint("TOPLEFT",16,-15);self.detailTitle:SetWidth(278)
    self.detailSub=text(self.detailPanel,"small","LABEL");self.detailSub:SetPoint("TOPLEFT",16,-40);self.detailSub:SetWidth(278)
    self.hideCharacter=button(self.detailPanel,"Hide character",105,function()
        local c=self.detail and self.detail.character
        if not c or self.detail.kind~="character" then return end
        local key="ALTSTEWARD_HIDE_CHARACTER"
        StaticPopupDialogs[key]=StaticPopupDialogs[key] or {
            text="Hide %s from Alt Steward and alt upgrade suggestions? You can restore this character from the Characters tab.",
            button1="Hide character",button2=CANCEL or "Cancel",timeout=0,whileDead=true,hideOnEscape=true,
            OnAccept=function(_,guid) A.SetCharacterHidden(guid,true) end,
        }
        StaticPopup_Show(key,c.name.." (level "..(c.level or "?").." "..(c.class or "?")..")",nil,c.guid)
    end)
    self.hideCharacter:SetPoint("TOPRIGHT",-12,-9)
    self.gearAdvice=text(self.detailPanel,"small","LABEL")
    self.gearAdvice:SetPoint("TOPLEFT",16,-264);self.gearAdvice:SetWidth(278);self.gearAdvice:SetWordWrap(false)
    self.statPool,self.gearPool={},{}
    self.browse=button(self.detailPanel,"Browse items",132,function() end);self.browse:SetPoint("BOTTOMLEFT",14,12)
    self.craft=button(self.detailPanel,"Recipes",132,function() end);self.craft:SetPoint("BOTTOMRIGHT",-14,12)
    self.previous=button(f,"‹ Previous",100,function() self.offset=math.max(0,self.offset-#self.pool);self:PaintRows() end)
    self.previous:SetPoint("BOTTOMLEFT",22,20)
    self.next=button(f,"Next ›",100,function() self.offset=math.min(math.max(0,#self.rows-1),self.offset+#self.pool);self:PaintRows() end)
    self.next:SetPoint("LEFT",self.previous,"RIGHT",8,0)
    self.count=text(f,"small","LABEL");self.count:SetPoint("LEFT",self.next,"RIGHT",16,0)
    self.theme=text(f,"tiny","LABEL");self.theme:SetPoint("BOTTOMRIGHT",-24,25)
    self.theme:SetText(p and "Daylight · Read-only account snapshots" or ForeverForge and "ForeverForge · Read-only account snapshots" or "Read-only account snapshots")
    UISpecialFrames=UISpecialFrames or {};UISpecialFrames[#UISpecialFrames+1]="AltStewardWindow"
    f:SetScript("OnEvent",focusMouseWindow)
    f:SetScript("OnShow",function()
        f:RegisterEvent("GLOBAL_MOUSE_DOWN")
        self:SetWindowFocus(true)
        self:Refresh()
    end)
    f:SetScript("OnHide",function()
        f:UnregisterEvent("GLOBAL_MOUSE_DOWN")
        if self.orderPanel then self.orderPanel.key=false;self.orderPanel:Hide() end
    end)
    f:Hide()
    if p and p.On then p.On("StyleChanged",function()
        skin(f,true);skin(self.detailPanel)
        for _,b in ipairs(self.pool) do skin(b) end
        for _,entry in ipairs(self.labels) do tint(entry.font,entry.key) end
        self:Refresh()
    end,"AltSteward") end
end

function V:Open()
    self:Create()
    if self.window:IsShown() then
        self:SetWindowFocus(true)
        self.window:Raise()
        self:Refresh()
    else
        self.window:Show()
    end
end

function V:Toggle()
    self:Create()
    if self.window:IsShown() then self.window:Hide() else self.window:Show() end
end
