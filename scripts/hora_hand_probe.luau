--!strict
-- Hora hand-contact calibration test v0.3.3-idle-lock.
-- Ctrl+Shift+U: two owned actors only, static measured palm contact calibration.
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
    call("ENTITY::FREEZE_ENTITY_POSITION","h,b->",h,false)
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
    local fore=dist(elbow,hand)
    if fore<0.08 then return nil end
    -- Bone named hand is the wrist, not the grasp point. Estimate palm center
    -- from the projected forearm direction instead of overlapping both wrists.
    local palm=vec(hand.x+(hand.x-elbow.x)*0.075/fore,hand.y+(hand.y-elbow.y)*0.075/fore,hand.z+(hand.z-elbow.z)*0.075/fore)
    return {shoulder=shoulder,elbow=elbow,hand=hand,palm=palm,reach=reach+0.075}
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
    for _,lower in ipairs({0.26,0.18,0.12,0.06}) do
        local q=vec(p.x,p.y,p.z-lower)
        if dist(q,s1)<a.reach-0.02 and dist(q,s2)<b.reach-0.02 then return q end
    end
    return p
end
function host.customReady(): boolean return true end
-- Disable engine gestures/ambient overlays on our two owned peds only. Keep the
-- task-driven standing skeleton; do not stop the game's entire animation system.
local function suppressIdle(h:string):boolean
    local a=call("PED::SET_PED_CAN_PLAY_AMBIENT_ANIMS","h,b->",h,false)
    local b=call("PED::SET_PED_CAN_PLAY_GESTURE_ANIMS","h,b,i32->",h,false,0)
    local c=call("PED::SET_PED_CAN_PLAY_AMBIENT_BASE_ANIMS","h,b->",h,false)
    call("PED::SET_PED_CAN_ARM_IK","h,b->",h,false)
    call("PED::SET_PED_CAN_HEAD_IK","h,b->",h,false)
    call("PED::SET_PED_CAN_USE_AUTO_CONVERSATION_LOOKAT","h,b->",h,false)
    return a and b and c
end
function host.startCustom(h:string): boolean
    -- Once at start only: cancel already-playing idle gestures before standstill.
    call("TASK::CLEAR_PED_TASKS_IMMEDIATELY","h,b,b->",h,false,true)
    local locked=suppressIdle(h)
    call("TASK::TASK_STAND_STILL","h,i32->",h,120000)
    call("ENTITY::FREEZE_ENTITY_POSITION","h,b->",h,true)
    host.log("Idle/gesture suppression accepted="..tostring(locked))
    return true
end
function host.stopCustom(h:string)
    if vise.anim and vise.anim.pose and vise.anim.pose.clear_all and exists(h) then pcall(vise.anim.pose.clear_all,h) end
end
function host.startStock(h:string): boolean return false end
local director=Core.new(host,{count=4,radius=1.65,forward=6.5})
local held=false
-- Bounded feedback-based coordinate descent. It measures the actual wrist in
-- world coordinates after applying additive local rotations on the idle pose.
local timer,acc,report=0,0,0
local target:any=nil
local lastTask=0
local baseline:number?=nil
local refused=false
local done=false
local calibrations:any={}
local function copy(t:any):any return {t[1],t[2],t[3],t[4],t[5],t[6]} end
local function quat(x:number,y:number,z:number):any
    local cx,sx=math.cos(x/2),math.sin(x/2)
    local cy,sy=math.cos(y/2),math.sin(y/2)
    local cz,sz=math.cos(z/2),math.sin(z/2)
    return {x=sx*cy*cz-cx*sy*sz,y=cx*sy*cz+sx*cy*sz,z=cx*cy*sz-sx*sy*cz,w=cx*cy*cz+sx*sy*sz}
end
local function apply(h:string,which:string,v:any):boolean
    if not vise.anim or not vise.anim.pose or type(vise.anim.pose.set_many)~="function" then return false end
    local bones={
        ["skel_"..which.."_upperarm"]={rot=quat(v[1],v[2],v[3])},
        ["skel_"..which.."_forearm"]={rot=quat(v[4],v[5],v[6])},
    }
    local ok,result,msg=pcall(vise.anim.pose.set_many,h,bones,{weight=1,additive=true,ttl_ms=900})
    if not ok or result==false or result==nil then host.log("Pose batch rejected: "..tostring(msg or result));return false end
    return true
end
local function cost(arm:any,p:any):number
    local s,e=arm.shoulder,arm.elbow
    local d=dist(s,p)
    local crossing=0
    if d>0.01 then
        local projection=((e.x-s.x)*(p.x-s.x)+(e.y-s.y)*(p.y-s.y)+(e.z-s.z)*(p.z-s.z))/d
        crossing=math.max(0,projection-d+0.06)
    end
    local high=math.max(0,e.z-s.z+0.065)
    return dist(arm.palm,p)+1.4*crossing+0.40*high
end
local function newCalibration(h:string,which:string,loss:number):any
    return {h=h,which=which,best={0,0,0,0,0,0},loss=loss,axis=1,sign=1,round=1,step=0.36,settle=false,trial=nil,finished=false,drift=0}
end
local function nextTrial(c:any)
    if c.loss<0.045 or c.round>5 then c.finished=true;return end
    c.trial=copy(c.best)
    local limit=c.axis<=3 and 1.35 or 1.1
    c.trial[c.axis]=math.clamp(c.trial[c.axis]+c.sign*c.step,-limit,limit)
    c.settle=true
end
local function advance(c:any,arm:any):boolean
    local loss=cost(arm,target)
    if c.finished then
        -- Idle animation can shift the optimum. Resume small local corrections
        -- only after repeated misses rather than holding a stale historical pose.
        if dist(arm.palm,target)>0.105 then c.drift+=1 else c.drift=0 end
        if c.drift>=3 then
            c.finished=false;c.axis=1;c.sign=1;c.round=1;c.step=0.16;c.loss=loss;c.settle=false;c.drift=0
            host.log(c.which.." arm drift detected; resuming palm calibration")
        else return apply(c.h,c.which,c.best) end
    end
    if c.settle then
        local accepted=loss<c.loss-0.007
        if accepted then c.best=copy(c.trial);c.loss=loss;c.axis+=1;c.sign=1
        elseif c.sign==1 then c.sign=-1
        else c.axis+=1;c.sign=1 end
        if c.axis>6 then
            host.log(string.format("%s arm iteration %d: best %.3f m",c.which,c.round,c.loss))
            c.axis=1;c.round+=1;c.step*=0.68
        end
        c.settle=false
    end
    nextTrial(c)
    return apply(c.h,c.which,c.finished and c.best or c.trial)
end
local function sample(dt:number)
    if director.state~="dancing" then timer=0;acc=0;report=0;target=nil;baseline=nil;refused=false;done=false;calibrations={};lastTask=0;return end
    if #director.actors~=2 or refused then return end
    timer+=math.clamp(dt,0,0.15);acc+=math.clamp(dt,0,0.15);report+=math.clamp(dt,0,0.15)
    if timer<0.7 or acc<0.36 then return end
    acc=0
    local h1,h2=director.actors[1],director.actors[2]
    if timer-lastTask>=5 then lastTask=timer;suppressIdle(h1);suppressIdle(h2) end
    local a,b=side(h1,"r"),side(h2,"l")
    if not a or not b then host.log("Bone sampling unavailable; no FK applied.");refused=true;return end
    if not target then
        local p=grip(a,b);baseline=dist(a.palm,b.palm)
        host.log(string.format("Baseline palm gap=%.3f m; arm reach=%.3f/%.3f m; shoulder gap=%.3f m",baseline,a.reach,b.reach,dist(a.shoulder,b.shoulder)))
        if not p then host.log("No shared reachable grip; repositioning required.");refused=true;return end
        target=p
        local poseAvailable=vise.anim and vise.anim.pose and vise.anim.pose.is_available
        if poseAvailable then local ok,result=pcall(poseAvailable);host.log("Pose service available="..tostring(ok and result)) end
        calibrations={newCalibration(h1,"r",cost(a,target)),newCalibration(h2,"l",cost(b,target))}
        host.log("FK calibration begins: measuring both wrists after each joint correction.")
    end
    if not advance(calibrations[1],a) or not advance(calibrations[2],b) then
        host.log("FK calibration refused; stopping the probe, no stock fallback.");refused=true;return
    end
    if report>=1.8 then
        report=0
        host.log(string.format("Palm gap=%.3f m errors=%.3f/%.3f best=%.3f/%.3f",dist(a.palm,b.palm),dist(a.palm,target),dist(b.palm,target),calibrations[1].loss,calibrations[2].loss))
    end
    if not calibrations[1].finished or not calibrations[2].finished then done=false end
    if not done and calibrations[1].finished and calibrations[2].finished then
        done=true;host.log(string.format("FK calibration finished. Best target errors %.3f/%.3f. Hold pose until U.",calibrations[1].loss,calibrations[2].loss))
    end
end
vise.on_tick(function(dt:number)
    if not native.available() then return end
    local down=vise.input.is_down(0x11) and vise.input.is_down(0x10) and vise.input.is_down(0x55)
    if down and not held then
        if director.state~="idle" then director:stop("manual")
        elseif native.resolve("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE") and vise.anim and vise.anim.pose and type(vise.anim.pose.set_many)=="function" then
            local px,py,pz,hd=host.player()
            if px and py and pz and hd and director:start(true) then
                local cx,cy=px-math.sin(hd)*5.5,py+math.cos(hd)*5.5
                -- Same heading, side by side; right hand of left actor faces left hand of right actor.
                local dx,dy=math.cos(hd)*0.50,math.sin(hd)*0.50
                director.points={{x=cx-dx,y=cy-dy,z=pz,heading=hd},{x=cx+dx,y=cy+dy,z=pz,heading=hd}}
                director.index=1
                host.log("Pair calibration started; no other actor will be modified.")
            end
        else host.log("Required FK or position service unavailable.") end
    end
    held=down
    director:tick(dt)
    sample(dt)
end)
vise.on_unload(function(reason) if reason~="shutdown" and native.available() then director:unload() end end)
host.log("v0.3.3 idle-lock pair probe ready: Ctrl+Shift+U. Stop H/J first. Stand on flat sand.")
