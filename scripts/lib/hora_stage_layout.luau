--!strict
-- Geometry-only stage layout. Coordinates are local X/right and Y/forward.
local M={}
function M.world(a:any,x:number,y:number,z:number):any
    local c,s=math.cos(a.heading),math.sin(a.heading)
    return {x=a.x+c*x-s*y,y=a.y+s*x+c*y,z=z,heading=a.heading}
end
function M.deck(d:any):any
    if not d then return nil end
    local w,l,h=d.max.x-d.min.x,d.max.y-d.min.y,d.max.z-d.min.z
    if w<.45 or l<.45 or w>10 or l>8 or h<.04 or h>1.3 then return nil end
    local nx,ny=math.ceil(8.0/w),math.ceil(4.2/l)
    -- Stack only complete flat modules, with a bounded prop count and a full base.
    local layers=math.ceil(.68/h)
    if layers>4 or nx*ny*layers>48 then return nil end
    local tiles={}
    for k=0,layers-1 do for i=1,nx do for j=1,ny do
        table.insert(tiles,{x=(i-(nx+1)*.5)*w-(d.min.x+d.max.x)*.5,y=(j-(ny+1)*.5)*l-(d.min.y+d.max.y)*.5,z=k*h-d.min.z})
    end end end
    return {w=nx*w,l=ny*l,h=layers*h,tiles=tiles,layers=layers}
end
function M.bounds(lo:any,hi:any):any
    for _,k in ipairs({"x","y","z"}) do
        if type(lo[k])~="number" or type(hi[k])~="number" or lo[k]~=lo[k] or hi[k]~=hi[k] or math.abs(lo[k])>30 or math.abs(hi[k])>30 or hi[k]-lo[k]<.001 then return nil end
    end
    return {min=lo,max=hi}
end
function M.plan():{any}
    return {
        {key="mic",model="0x1F9585727E69B211",x=0,y=-1.05}, -- vise-validate: model-hash
        {key="keys",model="0x37DCFCA918E86E77",x=-2.15,y=.25}, -- vise-validate: model-hash; includes its own X stand
        {key="drums",model="0x21D04418ACC5300D",x=2.1,y=.45}, -- vise-validate: model-hash
        {key="speaker_left",model="0x5FBFAF5625BAE5BD",x=-3.5,y=-1.4,flip=true}, -- vise-validate: model-hash
        {key="speaker_right",model="0x5FBFAF5625BAE5BD",x=3.5,y=-1.4,flip=true}, -- vise-validate: model-hash
        {key="stage_radio",model="0xCFB4AD68C80E22A4",x=0,y=1.30}, -- vise-validate: model-hash
        {key="portable_radio",model="0x0BC2D03B8F26694C",x=.55,y=1.30}, -- vise-validate: model-hash
        {key="light_left",model="0xEBB81FCE0930B766",x=-3.3,y=1.55}, -- vise-validate: model-hash
        {key="light_right",model="0xEBB81FCE0930B766",x=3.3,y=1.55}, -- vise-validate: model-hash
    }
end
return M
