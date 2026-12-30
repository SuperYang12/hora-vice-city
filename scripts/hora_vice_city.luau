--!strict
-- Hora de Vice City v0.1.0 - separate opt-in filming scene.
-- Ctrl+Shift+H starts/stops original choreography; Ctrl+Shift+J starts/stops stock dance fallback.
-- Native contracts pinned to VISE 1.2.2 / build 1.0.2.1.
local Core=require("hora_core")
local DICT="hora_vice_city"
local CLIP="hora_opt_in"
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
local requested=false
function host.customReady(): boolean
    if not vise.anim then return false end
    local ok,loaded=pcall(vise.anim.has_dict_loaded,DICT)
    if ok and loaded==true then return true end
    if not requested then
        local ex,yes=pcall(vise.anim.dict_exists,DICT)
        if ex and yes then requested=true;pcall(vise.anim.request_dict,DICT) end
    end
    return false
end
function host.startCustom(h: string): boolean
    if not vise.anim then return false end
    local ok,result=pcall(vise.anim.play,h,DICT,CLIP,{
        loop=true, additive=true, secondary=false, blend_in=0.15, blend_out=0.2,
        rate=1,start_phase=0, auto_request=false, weight=0.70,
    })
    return ok and type(result)=="table" and result.status=="playing"
end
function host.stopCustom(h: string)
    if vise.anim and exists(h) then pcall(vise.anim.stop,h,DICT,CLIP,0.2) end
end
function host.startStock(h: string): boolean
    local ok=call("TASK::TASK_START_SCENARIO_IN_PLACE_HASH","h,u32,i32,b,u32,f32,b->",h,SCENARIO,-1,false,0,0.0,false)
    return ok
end
local director=Core.new(host)
local heldH,heldJ=false,false
local function safe_start(mode: boolean)
    if director.state~="idle" then director:stop("manual"); return end
    for _,n in ipairs({"VISE::_CREATE_PED_TRACKED","VISE::_CREATE_RESULT","VISE::_CREATE_RELEASE","TASK::TASK_START_SCENARIO_IN_PLACE_HASH"}) do
        if not native.resolve(n) then host.log("Required native unavailable: "..n);return end
    end
    requested=false
    if mode then host.customReady() end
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
end)
vise.on_unload(function(reason)
    if reason~="shutdown" and native.available() then
        director:unload()
        if requested and vise.anim then pcall(vise.anim.release_dict,DICT) end
    end
end)
host.log("Ready: Ctrl+Shift+H (original test), Ctrl+Shift+J (stock circle fallback). Stand on foot on open flat sand.")
