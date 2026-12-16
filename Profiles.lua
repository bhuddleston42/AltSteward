local _, A = ...
local points = {"CENTER","TOP","TOPLEFT","TOPRIGHT","LEFT","RIGHT","BOTTOM","BOTTOMLEFT","BOTTOMRIGHT"}
A.RegisterProfiles({
    title="Alt Steward", note="Display settings only. Your roster, bags and hidden characters stay as they are.",
    defaults={tooltipCounts=true, bothFactions=false, point="CENTER", x=0, y=0},
    rules={point=points, x={-20000,20000}, y={-20000,20000}},
    account={tooltipCounts=true, point=true, x=true, y=true},
    ready=function() return A.db and A.db.options end,
    read=function()
        local p = A.db.options.position or {}
        return {tooltipCounts=A.CountsEnabled(), bothFactions=A.BothFactions(), point=p[1], x=p[2], y=p[3]}
    end,
    write=function(v)
        A.db.options.position={v.point,v.x,v.y}
        local f=A.View.window
        if f then
            f:ClearAllPoints()
            f:SetPoint(v.point,UIParent,v.point,v.x,v.y)
        end
        A.SetCounts(v.tooltipCounts)
        A.SetBothFactions(v.bothFactions)
    end,
    panel={{"tooltipCounts","Tooltip counts"},{"bothFactions","Both factions"}},
})
