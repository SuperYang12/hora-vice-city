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
    local nx,ny=math.ceil(7.5/w),math.ceil(4.0/l)
    if nx*ny>30 then return nil end
    local tiles={}
    for i=1,nx do for j=1,ny do
        table.insert(tiles,{x=(i-(nx+1)*.5)*w-(d.min.x+d.max.x)*.5,y=(j-(ny+1)*.5)*l-(d.min.y+d.max.y)*.5,z=-d.min.z})
    end end
    return {w=nx*w,l=ny*l,h=h,tiles=tiles}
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
        {key="keyboard_stand",model="0x80FA0EF8543F37B4",x=-2.15,y=.25}, -- vise-validate: model-hash
        {key="keys",model="0x37DCFCA918E86E77",x=-2.15,y=.25,support="keyboard_stand"}, -- vise-validate: model-hash
        {key="drums",model="0x21D04418ACC5300D",x=2.1,y=.45}, -- vise-validate: model-hash
        {key="speaker_left",model="0x5FBFAF5625BAE5BD",x=-3.5,y=-1.4}, -- vise-validate: model-hash
        {key="speaker_right",model="0x5FBFAF5625BAE5BD",x=3.5,y=-1.4}, -- vise-validate: model-hash
        {key="light_left",model="0xEBB81FCE0930B766",x=-3.3,y=1.55}, -- vise-validate: model-hash
        {key="light_right",model="0xEBB81FCE0930B766",x=3.3,y=1.55}, -- vise-validate: model-hash
    }
end
return M
