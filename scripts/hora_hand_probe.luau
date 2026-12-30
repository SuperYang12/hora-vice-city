--!strict
-- Hora hand-contact calibration test v0.3.0-probe.
-- Ctrl+Shift+U: two owned actors only, static arm IK probe.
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
    vise.log("[HoraPair] "..msg)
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

-- This is a measurement probe, not the finished dance. The 11-cell signature is
-- corroborated for 1.0.2.1; slots 2/3 are a hypothesis and readback decides.
local function vec(x:number,y:number,z:number): any return {x=x,y=y,z=z} end
local function dist(a:any,b:any): number return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2) end
local function bone(h:string,name:string): any
    local ok,idx=call("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME","h,u32->i32",h,vise.joaat(name))
    if not ok or type(idx)~="number" or idx<0 then return nil end
    local got,x,y,z=call("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE","h,i32->v3",h,idx)
    if not got or type(x)~="number" or type(y)~="number" or type(z)~="number" or x~=x or y~=y or z~=z then return nil end
    return vec(x,y,z)
end
local function side(h:string,which:string): any
    local shoulder=bone(h,"skel_"..which.."_upperarm")
    local elbow=bone(h,"skel_"..which.."_forearm")
    local hand=bone(h,"skel_"..which.."_hand")
    if not shoulder or not elbow or not hand then return nil end
    local reach=dist(shoulder,elbow)+dist(elbow,hand)
    if reach<0.24 or reach>1.3 then return nil end
    return {shoulder=shoulder,elbow=elbow,hand=hand,reach=reach}
end
local function grip(a:any,b:any): any
    local s1,s2=a.shoulder,b.shoulder
    local d=dist(s1,s2)
    if d<0.02 or d>a.reach+b.reach-0.06 then return nil end
    local lo=math.max(0,d-b.reach+0.03)
    local hi=math.min(d,a.reach-0.03)
    if hi<lo then return nil end
    local w=(lo+hi)*0.5/d
    local p=vec(s1.x+(s2.x-s1.x)*w,s1.y+(s2.y-s1.y)*w,s1.z+(s2.z-s1.z)*w)
    -- Prefer a slightly lower, natural-looking grip if both arms can reach.
    for _,lower in ipairs({0.18,0.12,0.06}) do
        local q=vec(p.x,p.y,p.z-lower)
        if dist(q,s1)<a.reach-0.02 and dist(q,s2)<b.reach-0.02 then return q end
    end
    return p
end
function host.customReady(): boolean return true end
function host.startCustom(h:string): boolean
    -- Keep native idle posture; no malformed custom clip and no stock dance.
    call("TASK::TASK_STAND_STILL","h,i32->",h,15000)
    return true
end
function host.stopCustom(h:string) end
function host.startStock(h:string): boolean return false end
local director=Core.new(host,{count=4,radius=1.65,forward=6.5})
local held=false
local timer,acc,report=0,0,0
local target:any=nil
local baseline:number?=nil
local refused=false
local nullEntity=string.rep("\0",16)
local function ik(h:string,slot:number,p:any): boolean
    local ok=call("PED::SET_PED_CAN_ARM_IK","h,b->",h,true)
    if not ok then return false end
    -- Optional target entity is null; world-space offset semantics are experimental.
    return call("PED::SET_IK_TARGET","h,i32,h,i32,v3,i32,i32,i32->",h,slot,nullEntity,-1,p.x,p.y,p.z,0,-1,-1)
end
local function sample(dt:number)
    if director.state~="dancing" then timer=0;acc=0;report=0;target=nil;baseline=nil;refused=false;return end
    if #director.actors~=2 or refused then return end
    timer+=math.clamp(dt,0,0.15);acc+=math.clamp(dt,0,0.15);report+=math.clamp(dt,0,0.15)
    if timer<0.7 or acc<0.12 then return end
    acc=0
    local h1,h2=director.actors[1],director.actors[2]
    local a,b=side(h1,"r"),side(h2,"l")
    if not a or not b then host.log("Bone sampling unavailable; no IK applied.");refused=true;return end
    if not target then
        local p=grip(a,b);baseline=dist(a.hand,b.hand)
        host.log(string.format("Baseline hand gap=%.3f m; arm reach=%.3f/%.3f m; shoulder gap=%.3f m",baseline,a.reach,b.reach,dist(a.shoulder,b.shoulder)))
        if not p then host.log("No shared reachable grip; repositioning required.");refused=true;return end
        target=p
        host.log(string.format("Shared target %.3f %.3f %.3f; testing slots R=3 and L=2 (unverified)",p.x,p.y,p.z))
        if not ik(h1,3,p) or not ik(h2,2,p) then host.log("IK call refused; no blind retries.");refused=true;return end
    elseif timer<11 then
        if not ik(h1,3,target) or not ik(h2,2,target) then host.log("IK call refused after start.");refused=true;return end
    end
    if report>=0.9 then
        report=0
        host.log(string.format("Grip gap=%.3f m target errors=%.3f/%.3f; baseline=%.3f",dist(a.hand,b.hand),dist(a.hand,target),dist(b.hand,target),baseline or 0))
    end
    if timer>=12 then host.log("Probe complete; press U to remove the pair.");refused=true end
end
vise.on_tick(function(dt:number)
    if not native.available() then return end
    local down=vise.input.is_down(0x11) and vise.input.is_down(0x10) and vise.input.is_down(0x55)
    if down and not held then
        if director.state~="idle" then director:stop("manual")
        elseif native.resolve("PED::SET_IK_TARGET") and native.resolve("PED::SET_PED_CAN_ARM_IK") and native.resolve("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE") then
            local px,py,pz,hd=host.player()
            if px and py and pz and hd and director:start(true) then
                local cx,cy=px-math.sin(hd)*5.5,py+math.cos(hd)*5.5
                -- Same heading, side by side; right hand of left actor faces left hand of right actor.
                local dx,dy=math.cos(hd)*0.55,math.sin(hd)*0.55
                director.points={{x=cx-dx,y=cy-dy,z=pz,heading=hd},{x=cx+dx,y=cy+dy,z=pz,heading=hd}}
                director.index=1
                host.log("Pair calibration started; no other actor will be modified.")
            end
        else host.log("Required IK or position native unavailable.") end
    end
    held=down
    director:tick(dt)
    sample(dt)
end)
vise.on_unload(function(reason) if reason~="shutdown" and native.available() then director:unload() end end)
host.log("v0.3.0 pair probe ready: Ctrl+Shift+U. Stop H/J first. Stand on flat sand.")
