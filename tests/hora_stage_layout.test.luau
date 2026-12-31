local L=require("../scripts/lib/hora_stage_layout")
local function v(x,y,z) return {x=x,y=y,z=z} end
local b=L.bounds(v(-1,-1.5,-.1),v(1,1.5,.4)); assert(b)
local d=L.deck(b);assert(d and d.w>=8 and d.l>=4.2 and #d.tiles==16 and d.h==1 and d.layers==2)
assert(not L.deck(L.bounds(v(-.1,-.1,0),v(.1,.1,.2))))
assert(not L.deck(L.bounds(v(-1,-1,0),v(1,1,2))))
assert(not L.bounds(v(0,0,0),v(0,0,0)))
assert(not L.bounds(v(0/0,0,0),v(1,1,1)))
local a={x=10,y=20,heading=math.pi/2};local w=L.world(a,1,2,3);assert(math.abs(w.x-8)<1e-5 and math.abs(w.y-21)<1e-5 and w.z==3)
local seen={};for _,p in ipairs(L.plan()) do assert(not seen[p.key]);if p.support then assert(seen[p.support]) end;seen[p.key]=true end
print("Stage layout: 7/7 checks passed")
