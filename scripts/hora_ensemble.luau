--!strict
-- Hora v0.4.5 contact-lock ensemble.
-- Ctrl+Shift+I: rig-aware ensemble.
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
    vise.log("[HoraRig] "..msg)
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


local R=require("hora_rig")
local rigs:any={}
local function frame(h:string,name:string):any
    local id=vise.joaat(name)
    local function get(x:number,y:number,z:number):any
        local ok,a,b,c=call("PED::GET_PED_BONE_COORDS","h,u32,v3->v3",h,id,x,y,z)
        if not ok or type(a)~="number" or type(b)~="number" or type(c)~="number" or a~=a or b~=b or c~=c then return nil end
        return R.v(a,b,c)
    end
    local p=get(0,0,0);local x=get(.06,0,0);local y=get(0,.06,0);local z=get(0,0,.06)
    if not p or not x or not y or not z then return nil end
    x=R.sub(x,p);y=R.sub(y,p);z=R.sub(z,p)
    if R.norm(x)<.025 or R.norm(x)>.12 or R.norm(y)<.025 or R.norm(y)>.12 or R.norm(z)<.025 or R.norm(z)>.12 then return nil end
    local q=R.basis(x,y,z);if not q then return nil end
    return {p=p,q=q}
end
local function getpos(h:string,name:string):any
    local id=vise.joaat(name);local ok,x,y,z=call("PED::GET_PED_BONE_COORDS","h,u32,v3->v3",h,id,0,0,0)
    if not ok or type(x)~="number" or type(y)~="number" or type(z)~="number" or x~=x or y~=y or z~=z then return nil end
    return R.v(x,y,z)
end
local function chain(h:string,which:string,leg:boolean):any
    local pre="skel_"..which.."_";local parent,first,mid,last
    if leg then parent="skel_pelvis";first=pre.."thigh";mid=pre.."calf";last=pre.."foot"
    else parent=pre.."clavicle";first=pre.."upperarm";mid=pre.."forearm";last=pre.."hand" end
    local p,a,b,c=frame(h,parent),frame(h,first),frame(h,mid),frame(h,last)
    if not p or not a or not b or not c then return nil end
    local l1,l2=R.dist(a.p,b.p),R.dist(b.p,c.p)
    if l1<.1 or l2<.1 or l1>.8 or l2>.8 then return nil end
    return {parent=p,first=a,mid=b,last=c,names={first,mid,last},l1=l1,l2=l2,base={R.localq(p.q,a.q),R.localq(a.q,b.q),R.localq(b.q,c.q)}}
end
local function suppress(h:string)
    call("PED::SET_PED_CAN_PLAY_AMBIENT_ANIMS","h,b->",h,false)
    call("PED::SET_PED_CAN_PLAY_GESTURE_ANIMS","h,b,i32->",h,false,0)
    call("PED::SET_PED_CAN_PLAY_AMBIENT_BASE_ANIMS","h,b->",h,false)
    call("PED::SET_PED_CAN_ARM_IK","h,b->",h,false)
    call("PED::SET_PED_CAN_HEAD_IK","h,b->",h,false)
    call("PED::SET_PED_CAN_USE_AUTO_CONVERSATION_LOOKAT","h,b->",h,false)
end
function host.customReady():boolean return vise.anim~=nil and vise.anim.pose~=nil and type(vise.anim.pose.set_many)=="function" end
function host.startCustom(h:string):boolean
    call("TASK::CLEAR_PED_TASKS_IMMEDIATELY","h,b,b->",h,false,true);suppress(h)
    call("TASK::TASK_STAND_STILL","h,i32->",h,600000)
    call("ENTITY::FREEZE_ENTITY_POSITION","h,b->",h,true)
    return true
end
function host.stopCustom(h:string)
    if vise.anim and vise.anim.pose and vise.anim.pose.clear_all and exists(h) then pcall(vise.anim.pose.clear_all,h) end
    if exists(h) then call("ENTITY::FREEZE_ENTITY_POSITION","h,b->",h,false) end
end
function host.startStock(h:string):boolean return false end
local director=Core.new(host,{count=8,radius=1.48,forward=6.5})
local stage="idle";local elapsed=0;local motionTime=0;local acc=0;local sampleIdx=1;local rounds=0;local report=0;local cx,cy=0,0
local badGrip=0
local clockTarget=0
local softDt=1/30
local maxFrameDt=0
local lastAngle=0
local correctIdx=1
local correctionClock=0
local armAlpha=.25
local corrected=0
local updateCount=0
local cycleSamples=48
local cycleDuration=1.6
local turnSpeed=.205
local stanceFraction=.56
-- VISE permits 120k VM steps per callback. Build at most eight keys
-- per tick, with persistent cursors and regular contact refreshes.
local cacheActor,cacheLeg,cacheKey=1,1,0
local function cacheSlice():boolean
    for _=1,8 do
        local r=rigs[cacheActor]
        if not r then return true end
        if not r.lleg or not r.rleg then
            cacheActor+=1;cacheLeg=1;cacheKey=0
        else
            if not r.cycle then r.cycle={{},{}} end
            local c=cacheLeg==1 and r.lleg or r.rleg
            -- Two alternating lateral steps. During stance move the foot
            -- backward relative to the traveling root; during swing lift it
            -- and bring it ahead. This makes the visible feet travel rather
            -- than continuously skate under the rotating torso.
            local phase=(cacheKey/cycleSamples+(cacheLeg-1)*.5)%1
            local radius=math.sqrt((r.origin.x-cx)^2+(r.origin.y-cy)^2)
            local halfTravel=math.clamp(radius*turnSpeed*cycleDuration*stanceFraction*.5,.10,.16)
            local step,lift=0,0
            if phase<stanceFraction then
                step=halfTravel*(1-2*phase/stanceFraction)
            else
                local swing=(phase-stanceFraction)/(1-stanceFraction)
                local ease=swing*swing*(3-2*swing)
                step=halfTravel*(2*ease-1)
                lift=.11*math.sin(math.pi*swing)^1.5
            end
            local goal=R.add(c.last.p,R.add(R.mul(r.tangent,step),R.v(0,0,lift)))
            local q=R.limb(c,goal,r.forward,true)
            r.cycle[cacheLeg][cacheKey+1]=q or {first=c.base[1],mid=c.base[2],last=c.base[3]}
            cacheKey+=1
            if cacheKey>=cycleSamples then
                cacheKey=0;cacheLeg+=1
                if cacheLeg>2 then cacheLeg=1;cacheActor+=1 end
            end
        end
    end
    return cacheActor>#rigs
end
local poseOptions={weight=1,additive=false,ttl_ms=1800}
local components={"first","mid","last"}
-- Reuse the requested pose table and its quaternions. The hot path creates
-- no per-bone tables and avoids a second blend after startup.
local function blendInto(out:any,a:any,b:any,t:number)
    local sign=a.x*b.x+a.y*b.y+a.z*b.z+a.w*b.w<0 and -1 or 1
    local x,y,z,w=a.x*(1-t)+b.x*t*sign,a.y*(1-t)+b.y*t*sign,a.z*(1-t)+b.z*t*sign,a.w*(1-t)+b.w*t*sign
    local inv=1/math.sqrt(math.max(1e-12,x*x+y*y+z*z+w*w))
    out.x=x*inv;out.y=y*inv;out.z=z*inv;out.w=w*inv
end
local function batch(r:any, neutral:boolean, phase:number?):boolean
    if not r.bones then
        r.bones={};r.arms={r.left,r.right};r.legs={r.lleg,r.rleg}
        for _,c in ipairs(r.arms) do
            for _,name in ipairs(c.names) do r.bones[name]={rot=R.q(0,0,0,1)} end
        end
    end
    local bones=r.bones
    for _,c in ipairs(r.arms) do
        if not neutral and not c.solved then return false end
        for k,name in ipairs(components) do
            local target=neutral and c.base[k] or c.solved[name]
            if phase then
                if not c.displayed then c.displayed={} end
                if not c.displayed[k] then c.displayed[k]=R.q(target.x,target.y,target.z,target.w) end
                local out=c.displayed[k]
                blendInto(out,out,target,armAlpha)
                bones[c.names[k]].rot=out
            else
                c.displayed=nil;bones[c.names[k]].rot=target
            end
        end
    end
    if phase and r.cycle then
        local k=(phase%1)*cycleSamples;local j=math.floor(k);local t=k-j
        local blend=math.min(1,motionTime/.65)
        for i,c in ipairs(r.legs) do
            local a=r.cycle[i][j+1];local b=r.cycle[i][(j+1)%cycleSamples+1]
            for k2,name in ipairs(components) do
                local bn=c.names[k2]
                if not bones[bn] then bones[bn]={rot=R.q(0,0,0,1)} end
                local out=bones[bn].rot
                blendInto(out,a[name],b[name],t)
                if blend<1 then blendInto(out,c.base[k2],out,blend) end
            end
        end
    end
    local ok,res,why=pcall(vise.anim.pose.set_many,r.h,bones,poseOptions)
    if not ok or res==false or res==nil then host.log("Pose batch failed: "..tostring(why or res));return false end
    return true
end
local function capture(i:number):boolean
    local h=director.actors[i];local p=director.points[i]
    local ok,x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
    if not ok or type(x)~="number" then return false end
    local l,r=chain(h,"l",false),chain(h,"r",false)
    if not l or not r then host.log("Rig frame unavailable for actor "..i);return false end
    local ll,rl=chain(h,"l",true),chain(h,"r",true)
    local tx,ty=math.cos(p.heading),math.sin(p.heading)
    rigs[i]={h=h,left=l,right=r,lleg=ll,rleg=rl,origin=R.v(x,y,z),tangent=R.v(tx,ty,0),forward=R.v(-ty,tx,0),heading=p.heading}
    host.log(string.format("Actor %d rig read: arms %.2f/%.2f m; legs=%s",i,l.l1+l.l2,r.l1+r.l2,tostring(ll~=nil and rl~=nil)))
    return true
end
local function palm(r:any,c:any):any
    local e=getpos(r.h,c.names[2]);local h=getpos(r.h,c.names[3]);if not e or not h then return nil end
    local d=R.unit(R.sub(h,e));if not d then return nil end;return R.add(h,R.mul(d,.07))
end
local links:any={}
local function assign():boolean
    links={}
    for i=1,#rigs do
        local a,b=rigs[i],rigs[i%#rigs+1]
        local ar=R.dist(a.right.first.p,b.origin)<R.dist(a.left.first.p,b.origin) and a.right or a.left
        local bl=R.dist(b.left.first.p,a.origin)<R.dist(b.right.first.p,a.origin) and b.left or b.right
        if ar.link or bl.link then host.log("Ambiguous neighboring arm geometry");return false end
        local t=R.shared(ar.first.p,bl.first.p,ar.l1+ar.l2+.07,bl.l1+bl.l2+.07)
        if not t then host.log("Grip unreachable for pair "..i);return false end
        ar.link=true;bl.link=true;ar.target=t;bl.target=t
        table.insert(links,{a=a,b=b,ar=ar,bl=bl,target=t})
    end
    return true
end
local function solve(c:any):boolean
    local t=c.target;local d=R.unit(R.sub(t,c.first.p));if not d then return false end
    local wrist=R.sub(t,R.mul(d,.07));wrist=R.add(wrist,c.correction or R.v(0,0,0))
    local q=R.limb(c,wrist,R.v(0,0,-1));if not q then return false end;c.solved=q;return true
end
local function measure(): (number,number)
    local sum,max=0,0
    for _,l in ipairs(links) do
        local p,q=palm(l.a,l.ar),palm(l.b,l.bl);if not p or not q then return math.huge,math.huge end
        local d=R.dist(p,q);sum+=d;max=math.max(max,d)
        l.p,l.q=p,q
    end
    return sum/#links,max
end
-- Work in the original ring reference frame, using the previous submitted
-- transform. Correct one neighboring pair per slice, only shallow, persistent
-- discrepancies. Arms ease to the updated solution rather than snapping.
local function inverseOrbit(p:any,angle:number):any
    local co,si=math.cos(angle),math.sin(angle)
    local x,y=p.x-cx,p.y-cy
    return R.v(cx+co*x+si*y,cy-si*x+co*y,p.z)
end
local function contactCorrection():boolean
    local l=links[correctIdx];correctIdx=correctIdx%#links+1
    if not l then return false end
    local p,q=palm(l.a,l.ar),palm(l.b,l.bl)
    if not p or not q then return false end
    p,q=inverseOrbit(p,lastAngle),inverseOrbit(q,lastAngle)
    local gap=R.dist(p,q)
    -- Large transients are not reliable measurements. Keep the last valid
    -- contact pose until the next sample instead of chasing a bad skeleton.
    if gap>.44 or gap<.045 then return false end
    local mid=R.mul(R.add(p,q),.5)
    local goal=R.add(R.mul(l.target,.72),R.mul(mid,.28))
    for i,c in ipairs({l.ar,l.bl}) do
        local actual=i==1 and p or q
        local error=R.sub(goal,actual);local len=R.norm(error)
        if len>.035 and len<.31 then
            local old=c.correction or R.v(0,0,0)
            local corr=R.add(old,R.mul(error,.18));local n=R.norm(corr)
            if n>.17 then corr=R.mul(corr,.17/n) end
            local previous=c.solved;c.correction=corr
            if not solve(c) then c.correction=old;c.solved=previous else corrected+=1 end
        end
    end
    return true
end
local function reset() stage="idle";elapsed=0;motionTime=0;acc=0;report=0;sampleIdx=1;rounds=0;rigs={};links={};badGrip=0;updateCount=0;cacheActor=1;cacheLeg=1;cacheKey=0;clockTarget=0;softDt=1/30;maxFrameDt=0;lastAngle=0;correctIdx=1;correctionClock=0;corrected=0 end
local function tick(dt:number)
    if director.state~="dancing" then if stage~="idle" then reset() end;return end
    elapsed+=math.clamp(dt,0,.15);acc+=math.clamp(dt,0,.15);report+=math.clamp(dt,0,.15)
    if stage=="idle" then stage="settle";elapsed=0;host.log("Scanning actual bone coordinate bases; no guessed bind rotations.");return end
    if stage=="settle" then if elapsed<.8 then return end;stage="capture";acc=0 end
    if stage=="capture" then
        if acc<.12 then return end;acc=0
        if not capture(sampleIdx) then director:stop("rig read failed; no animation was forced");return end
        sampleIdx+=1
        if sampleIdx>#director.actors then
            if not assign() then director:stop("linked formation failed preflight");return end
            cx,cy=0,0;for _,p in ipairs(director.points) do cx+=p.x;cy+=p.y end;cx/=#director.points;cy/=#director.points
            for _,r in ipairs(rigs) do if not solve(r.left) or not solve(r.right) or not batch(r,false,nil) then director:stop("rig solve rejected");return end end
            stage="contact";acc=0;elapsed=0;host.log("Eight shared grip targets solved; measuring actual contact.")
        end
        return
    end
    if stage=="contact" then
        if acc<.45 then return end;acc=0
        local avg,max=measure();host.log(string.format("Grip validation %d: mean=%.3f m max=%.3f m",rounds,avg,max))
        if avg<.095 and max<.17 then
            stage="cache";acc=0;cacheActor=1;cacheLeg=1;cacheKey=0;host.log("Grip gate passed; preparing step keys in bounded slices while maintaining contact.");return
        end
        if rounds>=8 or avg>.65 then stage="hold";host.log("Grip validation below acceptance; holding still rather than hiding failure.");return end
        for _,l in ipairs(links) do
            if l.p and l.q then
                for _,c in ipairs({l.ar,l.bl}) do
                    local actual=c==l.ar and l.p or l.q
                    local delta=R.mul(R.sub(l.target,actual),.45)
                    local corr=R.add(c.correction or R.v(0,0,0),delta);local n=R.norm(corr)
                    c.correction=n>.23 and R.mul(corr,.23/n) or corr
                end
            end
        end
        for _,r in ipairs(rigs) do if not solve(r.left) or not solve(r.right) or not batch(r,false,nil) then director:stop("rig correction rejected");return end end
        rounds+=1;return
    end
    if stage=="cache" then
        local complete=cacheSlice()
        if acc>=.20 or complete then
            acc=0
            for _,r in ipairs(rigs) do
                if not batch(r,false,nil) then director:stop("contact refresh failed");return end
            end
        end
        if complete then
            stage="rotate";motionTime=0;clockTarget=0;softDt=1/30;maxFrameDt=0;acc=0;badGrip=0;updateCount=0;report=0;lastAngle=0;correctIdx=1;correctionClock=0;corrected=0
            host.log("Step cache complete; per-frame ring motion started.")
        end
        return
    end
    if stage=="hold" then if acc>=.5 then acc=0;for _,r in ipairs(rigs) do if not batch(r,false,r.cycle and motionTime/cycleDuration or nil) then director:stop("hold pose refresh failed");return end end end;return end
    if stage=="rotate" then
        -- Smooth sudden frame-time changes, with bounded catch-up to the
        -- shared real-time clock. One monotonic phase drives every actor.
        local delta=math.clamp(dt,0,.12)
        armAlpha=1-math.exp(-9*delta)
        correctionClock+=delta
        if correctionClock>=.10 then correctionClock=0;contactCorrection() end
        clockTarget+=delta;maxFrameDt=math.max(maxFrameDt,delta)
        softDt+=.28*(delta-softDt)
        local error=clockTarget-motionTime
        motionTime+=math.clamp(softDt+.22*error,0,math.min(.09,math.max(0,error+.015)))
        -- Called on every game frame: do not discard accumulated delta at a 20 Hz boundary.
        acc=0;updateCount+=1
        -- Monotonic rotation with gentle acceleration at each footstep.
        local angle=motionTime*turnSpeed+.006*math.sin(motionTime/cycleDuration*math.pi*4)
        local co,si=math.cos(angle),math.sin(angle)
        for _,r in ipairs(rigs) do
            local dx,dy=r.origin.x-cx,r.origin.y-cy
            call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET","h,v3,b,b,b,f32->",r.h,cx+co*dx-si*dy,cy+si*dx+co*dy,r.origin.z,false,false,false,0.0)
            call("ENTITY::SET_ENTITY_HEADING","h,f32->",r.h,(r.heading+angle)%(2*math.pi))
            if not batch(r,false,motionTime/cycleDuration) then director:stop("pose rejected during rotation");return end
        end
        lastAngle=angle
        if report>=2 then
            local sec=report;report=0;local avg,max=measure();host.log(string.format("Rotating grip mean=%.3f m max=%.3f m cadence=%.1f updates/s max_dt=%.1f ms grip_corrections=%d",avg,max,updateCount/sec,maxFrameDt*1000,corrected));updateCount=0;maxFrameDt=0;corrected=0
            if avg>.33 or max>1.0 then badGrip+=1 else badGrip=0 end
            if badGrip>=3 then stage="hold";host.log("Ring paused: persistent grip drift beyond tolerance.") end
        end
    end
end
local held=false
vise.on_tick(function(dt:number)
    if not native.available() then return end
    local down=vise.input.is_down(0x11) and vise.input.is_down(0x10) and vise.input.is_down(0x49)
    if down and not held then
        if director.state~="idle" then director:stop("manual");reset()
        elseif native.resolve("PED::GET_PED_BONE_COORDS") and host.customReady() then reset();director:start(true)
        else host.log("Rig API unavailable") end
    end
    held=down;director:tick(dt);tick(dt)
end)
vise.on_unload(function(reason) if reason~="shutdown" and native.available() then director:unload() end end)
host.log("v0.4.5 contact-lock ensemble ready: Ctrl+Shift+I to start/stop. Stop U/H/J first.")
