unpack=unpack or table.unpack;table.unpack=table.unpack or unpack
TestAddon={}
Mock={now=100000,frames={},timers={},combat=false,guid="Player-1-one",money=12050,level=20,bankSlots=2,bagError=false,mailCount=1,mailTotal=1,mailQuantity=3}
function GetServerTime()return Mock.now end
function time()return Mock.now end
function InCombatLockdown()return Mock.combat end
function UnitGUID()return Mock.guid end
function UnitName()return "Examplemage","Kal" end
function RegionalUniqueNamesEnabled()return true end
function UnitClass()return "Mage","MAGE" end
function UnitRace()return "Human","Human" end
function UnitFactionGroup()return "Alliance" end
function GetRealmName()return "Forever" end
function UnitLevel()return Mock.level end
function GetMoney()return Mock.money end
function GetRealZoneText()return "Stormwind" end
function GetBindLocation()return "Goldshire" end
function UnitXPMax()return 1000 end
function GetXPExhaustion()return 400 end
function GetProfessions()if Mock.profFail then error("loading")end;return 1 end
function GetProfessionInfo()return "Tailoring",134400,100,150,nil,nil,197 end
NUM_BAG_SLOTS=0
ATTACHMENTS_MAX_RECEIVE=2
C_Timer={After=function(delay,fn)table.insert(Mock.timers,{at=Mock.now+delay,fn=fn})end}
function Mock.drain()
 local guard=0
 while #Mock.timers>0 do
  table.sort(Mock.timers,function(a,b)return a.at<b.at end)
  local t=table.remove(Mock.timers,1);Mock.now=math.max(Mock.now,t.at);t.fn();guard=guard+1;assert(guard<300,"timer loop")
 end
end
function Mock.event(name,arg)
 local copy={table.unpack(Mock.frames)}
 for _,f in ipairs(copy)do if f.events[name] and f.scripts.OnEvent then f.scripts.OnEvent(f,name,arg)end end
end
local methods={}
function methods:SetScript(key,fn)self.scripts[key]=fn end
function methods:RegisterEvent(key)self.events[key]=true end
function methods:CreateFontString()return CreateFrame("Font")end
function methods:CreateTexture()return CreateFrame("Texture")end
function methods:SetText(value)self.text=value;if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self)end end
function methods:GetText()return self.text or ""end
function methods:SetSize(w,h)self.width=w;self.height=h end
function methods:SetWidth(w)self.width=w end
function methods:SetHeight(h)self.height=h end
function methods:GetWidth()return self.width or 310 end
function methods:GetHeight()return self.height or 426 end
function methods:Show()local hidden=self.hidden;self.hidden=false;if hidden and self.scripts.OnShow then self.scripts.OnShow(self)end end
function methods:Hide()self.hidden=true end
function methods:IsShown()return not self.hidden end
function methods:SetShown(value)if value then self:Show()else self:Hide()end end
function methods:SetEnabled(value)self.enabled=value end
function methods:SetChecked(value)self.checked=value end
function methods:GetChecked()return self.checked end
function methods:SetPoint(...)self.point={...}end
function methods:GetPoint()return table.unpack(self.point or {"CENTER",nil,"CENTER",0,0})end
function methods:GetParent()return self.parent end
function methods:SetTexture(value)self.texture=value end
function methods:SetTexCoord(...)self.coords={...}end
function methods:SetFont(...)self.font={...}end
function methods:Noop()end
setmetatable(methods,{__index=function()return methods.Noop end})
function CreateFrame(kind,name,parent)
 local f=setmetatable({kind=kind,name=name,parent=parent,scripts={},events={}}, {__index=methods})
 table.insert(Mock.frames,f);if name then _G[name]=f end;return f
end
UIParent=CreateFrame("Frame");UIParent:SetSize(1920,1080)
GameTooltip=CreateFrame("Frame")
SlashCmdList={};UISpecialFrames={}
STANDARD_TEXT_FONT="Fonts\\FRIZQT__.TTF"
CLASS_ICON_TCOORDS={MAGE={0,.25,0,.25}}
RAID_CLASS_COLORS={MAGE={r=.2,g=.8,b=1}}
C_Container={
 GetContainerNumSlots=function(id)if id==0 then return 2 else return Mock.bankSlots end end,
 GetContainerNumFreeSlots=function()return 1 end,
 GetContainerItemInfo=function(id,slot)
  if Mock.bagError then error("loading")end
  if slot==1 then return {itemID=id==0 and 100 or 200,stackCount=5,hyperlink=id==0 and "item:100:of-frost" or "item:200",iconFileID=134400,quality=2}end
 end}
Enum={BankType={Character=1,Account=2}}
C_Bank={CanViewBank=function()return true end,FetchPurchasedBankTabData=function(kind)return{{ID=kind==1 and 6 or 12}}end}
function GetInventoryItemID(_,slot)if not Mock.emptyGear and slot==16 then return 300 end end
function GetInventoryItemLink()return "item:300"end
function GetInventoryItemTexture()return 134400 end
function GetInboxNumItems()return Mock.mailCount,Mock.mailTotal end
function GetInboxHeaderInfo()return nil,nil,"Sender","Subject",20,nil,3,1 end
function GetInboxItem(_,slot)if slot==1 then return "Cloth",400,134400,Mock.mailQuantity,1 end end
function GetInboxItemLink()return "item:400"end
C_Item={GetItemInfo=function(key)
 if key=="item:100:of-frost" then return "Robe of Frost"end
 if key==100 then return "Robe"end
 return "Material "..tostring(key)
end,RequestLoadItemDataByID=function()end}
Mock.recipeIDs={10,11,12}
C_TradeSkillUI={
 IsTradeSkillLinked=function()return Mock.linked end,
 GetBaseProfessionInfo=function()return {professionID=197,professionName="Tailoring"}end,
 GetAllRecipeIDs=function()return Mock.recipeIDs end,
 GetRecipeInfo=function(id)if Mock.recipeFail then return end;return {name="Recipe "..id,learned=id~=12,icon=134400}end,
 GetRecipeCooldown=function(id)return id==10 and 60 or 0 end,
 GetRecipeItemLink=function(id)return "item:"..id end,
 GetRecipeSchematic=function()return {reagentSlotSchematics={{quantityRequired=4,reagents={{itemID=400}}}}}end}
FACTION_STANDING_LABEL5="Friendly"
C_Reputation={GetNumFactions=function()return 1 end,GetFactionDataByIndex=function()return {factionID=72,name="Stormwind",reaction=5,currentStanding=1000,currentReactionThreshold=0,nextReactionThreshold=3000}end}
function RequestRaidInfo()Mock.raidRequested=true end
function GetNumSavedInstances()return Mock.noLock and 0 or 1 end
function GetSavedInstanceInfo()return "Deadmines",33,500,1,true,false,nil,false,5,"Normal",4,2 end
