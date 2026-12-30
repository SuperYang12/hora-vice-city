--!strict
-- Hora de Vice City v0.2.0 - procedural pose director; separate opt-in filming scene.
-- Ctrl+Shift+H starts/stops original choreography; Ctrl+Shift+J starts/stops stock dance fallback.
-- Native contracts pinned to VISE 1.2.2 / build 1.0.2.1.
local Core=require("hora_core")
local SCENARIO=0x562CB17D -- catalog: stand_dance_latin_med
local CAST={
    "0x005EECF9D1881384", "0xB54CFC21ABEA6939", -- vise-validate: model-hash
    "0x885AFD55813398D7", "0xCC485E52964117DD", -- vise-validate: model-hash
    "0x11CE72690BB236BC", "0xC6ED32E34FA2199E", -- vise-validate: model-hash
    "0x72EAD4A78A790245", "0xF40449ACF1E3BEE4", -- vise-validate: model-hash
}
local native=vise.native
local function call(name: string, sig: string, ...: any): (boolean,...any)
    return pcall(native.call,name,sig,...)
end
local function exists(h: string): boolean
    if not native.available() or not native.handle_valid(h) then return false end
    local ok,yes=call("ENTITY::DOES_ENTITY_EXIST","h->b",h)
    return ok and yes==true
end
local host: any={}
function host.log(msg: string)
    vise.log("[Hora] "..msg)
end
function host.player()
    if not native.available() then return nil end
    local ok,h=call("PLAYER::PLAYER_PED_ID","->h")
    if not ok or not exists(h) then return nil end
    local onFoot,foot=call("PED::IS_PED_ON_FOOT","h->b",h)
    if not onFoot or foot~=true then return nil end
    local op,x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
    local oh,heading=call("ENTITY::GET_ENTITY_HEADING","h->f32",h)
    if not op or not oh or type(x)~="number" or type(y)~="number" or type(z)~="number" then return nil end
    return x,y,z,heading
end
function host.ground(x: number,y: number,z: number)
    local height=buffer.create(4);local normal=buffer.create(16)
    local ok,hit=call("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD","v3,buf,buf->b",x,y,z+2,height,normal)
    if not ok or hit~=true then return nil end
    local gz=buffer.readf32(height,0)
    local nz=buffer.readf32(normal,8)
    if gz~=gz or math.abs(gz)>2700 or nz~=nz or nz<0.70 then return nil end
    return gz
end
function host.queue(i: number,p: any)
    local m=CAST[((i-1)%#CAST)+1]
    local ok,id=call("VISE::_CREATE_PED_TRACKED","u64,v3,f32->u32",m,p.x,p.y,p.z,p.heading)
    if ok and type(id)=="number" and id>0 then return id end
    return nil
end
function host.poll(id: number)
    local ok,st,h=call("VISE::_CREATE_RESULT","u32->i32,h",id)
    if not ok or type(st)~="number" then return 3,nil end
    return st,h
end
function host.release(id: number)
    call("VISE::_CREATE_RELEASE","u32->",id)
end
host.exists=exists
function host.configure(h: string,p: any)
    if not exists(h) then return false end
    local ok=call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",h,true,true)
    if not ok then return false end
    call("ENTITY::SET_ENTITY_VISIBLE","h,b->",h,true)
    call("ENTITY::SET_ENTITY_ALPHA","h,i32,b->",h,255,false)
    call("ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY","h,b->b",h,false)
    call("ENTITY::SET_ENTITY_HEADING","h,f32->",h,p.heading)
    call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h,b->",h,true)
    call("TASK::CLEAR_PED_TASKS","h,b->",h,true)
    return true
end
function host.remove(h: string)
    if not exists(h) then return end
    local b=buffer.create(16);buffer.writestring(b,0,h,16)
    call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",h,true,true)
    call("ENTITY::DELETE_ENTITY","buf->",b)
end
-- Keep the engine's grounded idle skeleton. Never play the malformed full-body clip.
-- Add small local rotation deltas to the current pose, with a short expiry.
local motion: any = {}
local elapsed=0
local stepAccumulator=0
local function q(axis: string, a: number): any
    local s=math.sin(a * 0.5)
    return {x=axis=="x" and s or 0, y=axis=="y" and s or 0, z=axis=="z" and s or 0, w=math.cos(a*0.5)}
end
local function pose(h: string,t: number): boolean
    if not vise.anim or not vise.anim.pose or not vise.anim.pose.set_many then return false end
    local p=2*math.pi*t/2.0
    local right=math.max(0,math.sin(2*p))
    local left=math.max(0,-math.sin(2*p))
    local wave=math.sin(2*p)
    local sway=math.sin(p)*0.06
    local bones={
        skel_l_upperarm={rot=q("z",-0.65+0.07*wave)},
        skel_r_upperarm={rot=q("z",0.65-0.07*wave)},
        skel_l_forearm={rot=q("z",-0.18+0.03*wave)},
        skel_r_forearm={rot=q("z",0.18-0.03*wave)},
        skel_spine2={rot=q("y",sway)},
        skel_l_thigh={rot=q("y",0.09+0.08*wave)},
        skel_r_thigh={rot=q("y",-0.09+0.08*wave)},
        skel_l_calf={rot=q("x",0.18*left)},
        skel_r_calf={rot=q("x",0.18*right)},
        skel_l_foot={rot=q("x",-0.05*left)},
        skel_r_foot={rot=q("x",-0.05*right)},
    }
    local ok,result,why=pcall(vise.anim.pose.set_many,h,bones,{weight=0.85,additive=true,ttl_ms=220})
    if not ok or result==false or result==nil then
        if not motion.warned then host.log("Pose batch failed: "..tostring(why or result));motion.warned=true end
        return false
    end
    return true
end
function host.customReady(): boolean
    return vise.anim~=nil and vise.anim.pose~=nil and type(vise.anim.pose.set_many)=="function"
end
function host.startCustom(h: string): boolean
    local ok,x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
    if not ok or type(x)~="number" or type(y)~="number" or type(z)~="number" then return false end
    motion[h]={x=x,y=y,z=z}
    return pose(h,0)
end
function host.stopCustom(h: string)
    motion[h]=nil
    if vise.anim and vise.anim.pose and vise.anim.pose.clear and exists(h) then pcall(vise.anim.pose.clear,h) end
end
local function updateMotion(director: any,dt: number)
    if director.state~="dancing" or director.actualMode~="hora" then elapsed=0;stepAccumulator=0;return end
    elapsed+=math.clamp(dt,0,0.12);stepAccumulator+=math.clamp(dt,0,0.12)
    if stepAccumulator<0.05 then return end
    stepAccumulator=0
    local cx,cy=0,0
    for _,p in ipairs(director.points) do cx+=p.x;cy+=p.y end
    cx/=#director.points;cy/=#director.points
    -- Step twice, close the feet, pause slightly, then repeat around the circle.
    -- Bounded periodic motion on the inspected flat sand; never touch ambient peds.
    local angle=elapsed*0.11+0.035*math.sin(elapsed*math.pi*2)
    local radius=1.65+0.055*math.sin(elapsed*math.pi)
    for i,h in ipairs(director.actors) do
        local base=motion[h]
        if base and exists(h) then
            local p=director.points[i]
            local theta=math.atan2(p.y-cy,p.x-cx)+angle
            local x,y=cx+radius*math.cos(theta),cy+radius*math.sin(theta)
            local heading=math.atan2(x-cx,cy-y)%(2*math.pi)
            call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET","h,v3,b,b,b,f32->",h,x,y,base.z,false,false,false,0.0)
            call("ENTITY::SET_ENTITY_HEADING","h,f32->",h,heading)
            if not pose(h,elapsed) then director:stop("procedural pose failed");return end
        end
    end
end
function host.startStock(h: string): boolean
    local ok=call("TASK::TASK_START_SCENARIO_IN_PLACE_HASH","h,u32,i32,b,u32,f32,b->",h,SCENARIO,-1,false,0,0.0,false)
    return ok
end
local director=Core.new(host,{count=8,radius=1.65,forward=6.5})
local heldH,heldJ=false,false
local function safe_start(mode: boolean)
    if director.state~="idle" then director:stop("manual"); return end
    for _,n in ipairs({"VISE::_CREATE_PED_TRACKED","VISE::_CREATE_RESULT","VISE::_CREATE_RELEASE","TASK::TASK_START_SCENARIO_IN_PLACE_HASH"}) do
        if not native.resolve(n) then host.log("Required native unavailable: "..n);return end
    end
    motion={};elapsed=0;stepAccumulator=0
    director:start(mode)
end
vise.on_tick(function(dt: number)
    if not native.available() then return end
    -- Exact key virtual codes avoid collision with Vodka F10 and Cinematic Studio.
    local modifiers=vise.input.is_down(0x11) and vise.input.is_down(0x10)
    local h=modifiers and vise.input.is_down(0x48)
    local j=modifiers and vise.input.is_down(0x4A)
    if h and not heldH then safe_start(true) elseif j and not heldJ then safe_start(false) end
    heldH,heldJ=h,j
    director:tick(dt)
    updateMotion(director,dt)
end)
vise.on_unload(function(reason)
    if reason~="shutdown" and native.available() then
        director:unload()
    end
end)
host.log("v0.2.0 Ready: Ctrl+Shift+H (grounded procedural hora), Ctrl+Shift+J (stock baseline). Stand on foot on open flat sand.")
