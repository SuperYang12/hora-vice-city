--!strict
-- Hora v0.9.6 Hora Studio.
-- Ctrl+Shift+I: rig-aware ensemble.
-- Native contracts pinned to VISE 1.2.2 / build 1.0.2.1.
local Core=require("hora_core")
local Choreo=require("hora_choreo")
local SCENARIO=0x562CB17D -- catalog: stand_dance_latin_med
local CAST={
    "0x005EECF9D1881384", "0xB54CFC21ABEA6939", -- vise-validate: model-hash
    "0x885AFD55813398D7", "0xCC485E52964117DD", -- vise-validate: model-hash
    "0x11CE72690BB236BC", "0xC6ED32E34FA2199E", -- vise-validate: model-hash
    "0x72EAD4A78A790245", "0xF40449ACF1E3BEE4", -- vise-validate: model-hash
}
-- VISE v1.2.2 object_ped_catalog.hpp verified 64-bit model keys.
local JASON="0xB7431D4F0C0A634F" -- vise-validate: model-hash
local LUCIA="0xA6B910D64A400959" -- vise-validate: model-hash
local native=vise.native
local function call(name: string, sig: string, ...: any): (boolean,...any)
    return pcall(native.call,name,sig,...)
end
local function exists(h: string): boolean
    if not native.available() or not native.handle_valid(h) then return false end
    local ok,yes=call("ENTITY::DOES_ENTITY_EXIST","h->b",h)
    return ok and yes==true
end
local pivot:any=nil
local pivotRequest:number?=nil
local borrowedHandle:string?=nil
local borrowedActive=false
local borrowedPosed=false
local borrowedPoint:any=nil
local activeGuest:string?=nil
local guestRequest:number?=nil
local function currentPlayer():string?
    local ok,h=call("PLAYER::PLAYER_PED_ID","->h")
    if ok and type(h)=="string" and exists(h) then return h end
    return nil
end
local function isBorrowed(h:string):boolean return borrowedHandle~=nil and h==borrowedHandle end
local host: any={}
function host.log(msg: string)
    vise.log("[HoraRig] "..msg)
end
function host.player()
    if not native.available() then return nil end
    local h=currentPlayer();if not h then return nil end
    if borrowedActive and not isBorrowed(h) then return nil end
    if not borrowedActive then
        local onFoot,foot=call("PED::IS_PED_ON_FOOT","h->b",h)
        if not onFoot or foot~=true then return nil end
    end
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
    local m=(i==2 and activeGuest) or CAST[((i-1)%#CAST)+1]
    local ok,id=call("VISE::_CREATE_PED_TRACKED","u64,v3,f32->u32",m,p.x,p.y,p.z,p.heading)
    if ok and type(id)=="number" and id>0 then
        if i==2 and activeGuest then guestRequest=id;host.log("Guest duplicate tracked spawn requested: "..activeGuest) end
        return id
    end
    return nil
end
function host.poll(id: number)
    local ok,st,h=call("VISE::_CREATE_RESULT","u32->i32,h",id)
    if not ok or type(st)~="number" then return 3,nil end
    if guestRequest==id and st~=1 then host.log("Guest tracked spawn status="..tostring(st));guestRequest=nil end
    return st,h
end
function host.release(id: number)
    call("VISE::_CREATE_RELEASE","u32->",id)
end
host.exists=exists
function host.configure(h: string,p: any)
    if not exists(h) then return false end
    if isBorrowed(h) then borrowedPoint=p;return currentPlayer()==h end
    if h==currentPlayer() then return false end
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
    -- Hard guard even if a tracked-spawn response or caller misidentifies a
    -- real protagonist. The borrowed actor is never mission-owned/deleted.
    if isBorrowed(h) or h==currentPlayer() then host.log("Protected real player from deletion");return end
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
    call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h,b->",h,true)
end
local function clearGesture(h:string)
    -- Cancel secondary animations without clearing the attachment's primary
    -- task, which may detach an actor if removed indiscriminately.
    call("TASK::CLEAR_PED_SECONDARY_TASK","h->",h)
end
function host.customReady():boolean return vise.anim~=nil and vise.anim.pose~=nil and type(vise.anim.pose.set_many)=="function" end
function host.startCustom(h:string):boolean
    if isBorrowed(h) then
        if currentPlayer()~=h or not borrowedPoint or not (vise.anim.pose and vise.anim.pose.clear) then return false end
        local onFoot,foot=call("PED::IS_PED_ON_FOOT","h->b",h)
        local ok,x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
        if not onFoot or foot~=true or not ok or type(x)~="number" or type(y)~="number" or type(z)~="number" then return false end
        if (x-borrowedPoint.x)^2+(y-borrowedPoint.y)^2>.40^2 then host.log("Player moved during preparation; no player was moved back.");return false end
        local froze=call("ENTITY::FREEZE_ENTITY_POSITION","h,b->",h,true)
        if not froze then return false end
        borrowedActive=true;borrowedPosed=false
        -- No primary task resets, AI flags, mission ownership, model swaps,
        -- save writes or global input locks on the real protagonist.
        call("ENTITY::SET_ENTITY_HEADING","h,f32->",h,borrowedPoint.heading)
        host.log("Real player joined as borrowed actor; never delete.");return true
    end
    if h==currentPlayer() then return false end
    call("TASK::CLEAR_PED_TASKS_IMMEDIATELY","h,b,b->",h,false,true);suppress(h)
    clearGesture(h)
    call("TASK::TASK_STAND_STILL","h,i32->",h,600000);call("ENTITY::FREEZE_ENTITY_POSITION","h,b->",h,true)
    call("ENTITY::SET_ENTITY_LOD_DIST","h,i32->",h,100)
    return true
end
function host.stopCustom(h:string)
    if isBorrowed(h) or h==currentPlayer() then
        if isBorrowed(h) and borrowedActive then
            if exists(h) then
                if pivot then
                    local ok,linked=call("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY","h,h->b",h,pivot)
                    if ok and linked==true then call("ENTITY::DETACH_ENTITY","h,b,b->",h,true,true) end
                end
                if borrowedPosed and vise.anim and vise.anim.pose and vise.anim.pose.clear then
                    for _,side in ipairs({"l","r"}) do
                        for _,bone in ipairs({"upperarm","forearm","hand","thigh","calf","foot"}) do
                            pcall(vise.anim.pose.clear,h,"skel_"..side.."_"..bone)
                        end
                    end
                end
                call("ENTITY::FREEZE_ENTITY_POSITION","h,b->",h,false)
            end
            borrowedActive=false;borrowedPosed=false;host.log("Real player released and unfrozen; story actor retained.")
        end
        return
    end
    if pivot and exists(h) then call("ENTITY::DETACH_ENTITY","h,b,b->",h,true,true) end
    if vise.anim and vise.anim.pose and vise.anim.pose.clear and exists(h) then pcall(vise.anim.pose.clear,h) end
    if exists(h) then call("ENTITY::FREEZE_ENTITY_POSITION","h,b->",h,false) end
end
function host.startStock(h:string):boolean return false end
local director=Core.new(host,{count=8,radius=Choreo.radius(8),forward=6.5})
local chosenCount,chosenStyle,chosenBpm=50,1,145
local chosenCast=1
local castNames={"NPC-uri","Eu + NPC-uri","Eu + celalalt protagonist"}
local activeStyle,activeBpm,activeRadius=1,145,Choreo.radius(8)
local menuOpen=false
local menuRow=1
local menuNote="Choose a dance and start."
local styleNames={"Moldoveneasca / Campulung","Petrecere / upbeat"}
local stage="idle";local elapsed=0;local motionTime=0;local acc=0;local sampleIdx=1;local rounds=0;local report=0;local cx,cy=0,0
local badGrip=0
local updateCount=0
local cycleSamples=144
local crowd=false
local poseCursor=1
local solveCursor=1
local solveNext="contact"
local solveReason=""
local measureCursor=1
local measureSum,measureMax,measureValid=0,0,0
local cycleDuration=Choreo.duration(activeStyle,activeBpm)
local pivotPos:any=nil
local pivotBias:any=R.v(0,0,0)
local attached=0
local attachPhase="attach"
local attachWait=0
local attachDegrees=false
local stageAge=0
local gestureCursor=1
local gestureCount=0
local regripIdx=1
local regripRounds=0
local regripRetry=0
local regripGood=0
local refreshCount=0
local function clearPivot()
    if pivot and exists(pivot) then host.remove(pivot) end
    pivot=nil;pivotPos=nil;pivotBias=R.v(0,0,0);attached=0;attachWait=0;attachPhase="attach";attachDegrees=false
end
-- Cancelled requests still drain until the exact owned object is returned.
local function drainPivot()
    if not pivotRequest then return end
    local st,h=host.poll(pivotRequest)
    if st==2 then
        host.release(pivotRequest);pivotRequest=nil
        if h and exists(h) then host.remove(h) end
    elseif st~=1 then host.release(pivotRequest);pivotRequest=nil end
end
-- VISE permits 120k VM steps per callback. Build at most twelve keys
-- per tick, with persistent cursors and regular contact refreshes.
local cacheActor,cacheLeg,cacheKey=1,1,0
local function cacheSlice():boolean
    for _=1,(crowd and 16 or 12) do
        local r=rigs[cacheActor]
        if not r then return true end
        if not r.lleg or not r.rleg then
            cacheActor+=1;cacheLeg=1;cacheKey=0
        else
            if not r.cycle then r.cycle={{},{}} end
            local c=cacheLeg==1 and r.lleg or r.rleg
            local step,lift,inward=Choreo.foot(activeStyle,cacheKey/cycleSamples,cacheLeg,activeBpm,activeRadius)
            local goal=R.add(c.last.p,R.add(R.add(R.mul(r.tangent,step),R.mul(r.forward,inward)),R.v(0,0,lift)))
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
local function mixInto(out:any,a:any,b:any,t:number)
    local sign=a.x*b.x+a.y*b.y+a.z*b.z+a.w*b.w<0 and -1 or 1
    local x,y,z,w=a.x*(1-t)+b.x*t*sign,a.y*(1-t)+b.y*t*sign,a.z*(1-t)+b.z*t*sign,a.w*(1-t)+b.w*t*sign
    local inv=1/math.sqrt(math.max(1e-12,x*x+y*y+z*z+w*w))
    out.x=x*inv;out.y=y*inv;out.z=z*inv;out.w=w*inv
end
local function batch(r:any, neutral:boolean, phase:number?):boolean
    if not r.bones then r.bones={} end
    local bones=r.bones
    -- Arm references are refreshed after post-attachment regrip, but the
    -- per-bone map and leg quaternion storage survive every rendering tick.
    for _,c in ipairs({r.left,r.right}) do
        if not neutral and not c.solved then return false end
        for k,name in ipairs(components) do
            local bn=c.names[k];if not bones[bn] then bones[bn]={} end
            bones[bn].rot=neutral and c.base[k] or c.solved[name]
        end
    end
    if phase and r.cycle then
        local k=(phase%1)*cycleSamples;local j=math.floor(k);local t=k-j
        local blend=math.min(1,motionTime/.65)
        if not r.legs then r.legs={r.lleg,r.rleg} end
        for i,c in ipairs(r.legs) do
            local a=r.cycle[i][j+1];local b=r.cycle[i][(j+1)%cycleSamples+1]
            for k2,name in ipairs(components) do
                local bn=c.names[k2]
                if not bones[bn] then bones[bn]={rot=R.q(0,0,0,1)} end
                local out=bones[bn].rot;mixInto(out,a[name],b[name],t)
                if blend<1 then mixInto(out,c.base[k2],out,blend) end
            end
        end
    end
    local ok,res,why=pcall(vise.anim.pose.set_many,r.h,bones,poseOptions)
    if not ok or res==false or res==nil then host.log("Pose batch failed: "..tostring(why or res));return false end
    if isBorrowed(r.h) then borrowedPosed=true end
    return true
end
local function sweepPose(phase:number?):boolean
    local n=#rigs;if n==0 then return true end
    local count=crowd and math.min(n,phase and 18 or 10) or n
    local playerSeen=false
    for _=1,count do
        local r=rigs[poseCursor];poseCursor=poseCursor%n+1
        if r and r.left.solved and r.right.solved then
            if isBorrowed(r.h) then playerSeen=true end
            if not batch(r,false,phase) then return false end
        end
    end
    if crowd and phase and borrowedActive and not playerSeen and rigs[1] and isBorrowed(rigs[1].h) then
        if not batch(rigs[1],false,phase) then return false end
    end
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
local function assign(raiseHands:boolean?):boolean
    links={}
    for i=1,#rigs do
        local a,b=rigs[i],rigs[i%#rigs+1]
        local ar=R.dist(a.right.first.p,b.origin)<R.dist(a.left.first.p,b.origin) and a.right or a.left
        local bl=R.dist(b.left.first.p,a.origin)<R.dist(b.right.first.p,a.origin) and b.left or b.right
        if ar.link or bl.link then host.log("Ambiguous neighboring arm geometry");return false end
        local t=R.shared(ar.first.p,bl.first.p,ar.l1+ar.l2+.07,bl.l1+bl.l2+.07)
        if not t then host.log("Grip unreachable for pair "..i);return false end
        -- Traditional shoulder-height handhold, only when both actual arm
        -- lengths leave a comfortable reach margin. Keep the low fallback.
        if activeStyle==1 and raiseHands~=false then
            local high=R.add(t,R.v(0,0,.13))
            if R.dist(ar.first.p,high)<ar.l1+ar.l2+.035 and R.dist(bl.first.p,high)<bl.l1+bl.l2+.035 then t=high end
        end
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
local function resetMeasure() measureCursor=1;measureSum=0;measureMax=0;measureValid=0 end
local function validPalm(r:any,c:any):any
    local p=palm(r,c);if not p then return nil end
    if crowd then
        local ok,x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",r.h,true)
        if not ok or type(x)~="number" or type(y)~="number" or type(z)~="number" then return nil end
        if R.dist(p,R.v(x,y,z))>1.65 then return nil end -- stale/offscreen skeleton sample
    end
    return p
end
local function measure(): (number?,number?)
    local n=#links;if n==0 then return math.huge,math.huge end
    local cap=crowd and math.min(n,10) or n
    for _=1,cap do
        local l=links[measureCursor];if not l then break end
        local p,q=validPalm(l.a,l.ar),validPalm(l.b,l.bl);l.p,l.q=p,q
        if p and q then local d=R.dist(p,q);measureSum+=d;measureMax=math.max(measureMax,d);measureValid+=1 end
        measureCursor+=1
    end
    if measureCursor<=n then return nil,nil end
    local valid,sum,max=measureValid,measureSum,measureMax;resetMeasure()
    if valid<(crowd and math.ceil(n*.7) or n) then return math.huge,math.huge end
    return sum/valid,max
end
local function scheduleSolve(nextStage:string,reason:string)
    solveCursor=1;solveNext=nextStage;solveReason=reason;stage="solve_slice";acc=0;resetMeasure()
end
local function restoreFormation(reason:string)
    if borrowedActive then director:stop("player participation ended: "..reason);clearPivot();stage="hold";menuOpen=true;menuNote="Player released. Retry on flat sand.";return end
    host.log("Restoring original standing circle: "..reason)
    for _,r in ipairs(rigs) do
        if exists(r.h) then
            call("ENTITY::DETACH_ENTITY","h,b,b->",r.h,true,true)
            call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET","h,v3,b,b,b,f32->",r.h,r.origin.x,r.origin.y,r.origin.z,false,false,false,0)
            call("ENTITY::SET_ENTITY_HEADING","h,f32->",r.h,r.heading)
            call("ENTITY::FREEZE_ENTITY_POSITION","h,b->",r.h,true)
            suppress(r.h);clearGesture(r.h);batch(r,false,nil)
        end
    end
    clearPivot();stage="hold";acc=0;menuOpen=true;menuNote="Pivot calibration failed. Stop and retry."
end
local function reset() clearPivot();poseCursor=1;solveCursor=1;resetMeasure();borrowedHandle=nil;borrowedActive=false;borrowedPosed=false;borrowedPoint=nil;activeGuest=nil;guestRequest=nil;stageAge=0;gestureCursor=1;gestureCount=0;refreshCount=0;regripIdx=1;regripRounds=0;regripRetry=0;regripGood=0;stage="idle";elapsed=0;motionTime=0;acc=0;report=0;sampleIdx=1;rounds=0;rigs={};links={};badGrip=0;updateCount=0;cacheActor=1;cacheLeg=1;cacheKey=0 end
local function tick(dt:number)
    if director.state~="dancing" then if stage~="idle" then reset() end;drainPivot();return end
    elapsed+=math.clamp(dt,0,.15);acc+=math.clamp(dt,0,.15);report+=math.clamp(dt,0,.15);stageAge+=math.clamp(dt,0,.15)
    if stage=="idle" then stage="settle";elapsed=0;host.log("Scanning actual bone coordinate bases; no guessed bind rotations.");return end
    if stage=="settle" then if elapsed<.8 then return end;stage="capture";acc=0 end
    if stage=="capture" then
        if acc<.12 then return end;acc=0
        if not capture(sampleIdx) then director:stop("rig read failed; no animation was forced");return end
        sampleIdx+=1
        if sampleIdx>#director.actors then
            if not assign() then director:stop("linked formation failed preflight");return end
            cx,cy=0,0;for _,p in ipairs(director.points) do cx+=p.x;cy+=p.y end;cx/=#director.points;cy/=#director.points
            scheduleSolve("contact","rig solve rejected");elapsed=0;host.log(string.format("%d shared grip targets prepared; solving in slices.",#rigs))
        end
        return
    end
    if stage=="solve_slice" then
        local count=crowd and 5 or #rigs
        for _=1,count do
            local r=rigs[solveCursor];if not r then break end
            if not solve(r.left) or not solve(r.right) or not batch(r,false,nil) then director:stop(solveReason);return end
            solveCursor+=1
        end
        if solveCursor>#rigs then stage=solveNext;acc=0;stageAge=0;poseCursor=1;host.log("Pose solve complete: "..stage) end
        return
    end
    if stage=="contact" then
        if acc<.45 then return end;acc=0
        local avg,max=measure();if not avg or not max then return end;host.log(string.format("Grip validation %d: mean=%.3f m max=%.3f m",rounds,avg,max))
        if avg<(crowd and .21 or .18) and max<(crowd and .58 or .33) then
            stage="cache";acc=0;cacheActor=1;cacheLeg=1;cacheKey=0;host.log("Grip gate passed; preparing step keys in bounded slices while maintaining contact.");return
        end
        if rounds>=6 or avg>.65 then stage="hold";host.log("Grip validation below acceptance; holding still rather than hiding failure.");return end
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
        rounds+=1;scheduleSolve("contact","rig correction rejected");return
    end
    if stage=="cache" then
        local complete=cacheSlice()
        if acc>=.20 or complete then
            acc=0
            if not sweepPose(nil) then director:stop("contact refresh failed");return end
        end
        if complete then
            -- Use a known, previously spawned model; the cookbook sample prop
            -- was refused at runtime. Keep the ninth actor invisible and inert.
            local ok,id=call("VISE::_CREATE_PED_TRACKED","u64,v3,f32->u32",CAST[1],cx,cy,rigs[1].origin.z,0)
            if not ok or type(id)~="number" or id<=0 then director:stop("pivot creation refused");return end
            pivotRequest=id;stage="pivot_wait";stageAge=0;acc=0
            host.log("Step cache complete; preparing invisible shared pivot.")
        end
        return
    end
    if stage=="pivot_wait" then
        if acc>=.20 then acc=0;if not sweepPose(nil) then director:stop("pivot wait pose failed");return end end
        if not pivotRequest then director:stop("missing pivot request");return end
        local st,h=host.poll(pivotRequest)
        if st==2 then
            host.release(pivotRequest);pivotRequest=nil
            if not h or not exists(h) then director:stop("pivot missing");return end
            pivot=h
            call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",h,true,true)
            call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h,b->",h,true)
            call("TASK::CLEAR_PED_TASKS_IMMEDIATELY","h,b,b->",h,false,true)
            suppress(h)
            call("TASK::TASK_STAND_STILL","h,i32->",h,600000)
            call("ENTITY::SET_ENTITY_VISIBLE","h,b->",h,false)
            call("ENTITY::SET_ENTITY_COLLISION","h,b,b,b->",h,false,false,false)
            call("ENTITY::FREEZE_ENTITY_POSITION","h,b->",h,true)
            call("ENTITY::SET_ENTITY_HEADING","h,f32->",h,0)
            local ok,x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
            if not ok or type(x)~="number" or type(y)~="number" or type(z)~="number" then director:stop("pivot position unavailable");return end
            pivotPos=R.v(x,y,z);stage="pivot_attach";stageAge=0;acc=0;attached=0;attachPhase="attach";attachWait=0;return
        elseif st~=1 or stageAge>15 then host.log("Pivot request state="..tostring(st).." age="..string.format("%.2f",stageAge));director:stop("pivot failed to load");return end
        return
    end
    if stage=="pivot_attach" then
        if not pivot or not exists(pivot) then director:stop("pivot lost");return end
        if acc>=.2 then acc=0;if not sweepPose(nil) then director:stop("attachment pose failed");return end end
        local r=rigs[attached+1]
        if not r then stage="pivot_check";stageAge=0;acc=0;regripGood=0;regripRounds=0;return end
        if attachPhase=="attach" then
            if not r.attachBias then r.attachBias=pivotBias;r.attachRetries=0 end
            local dx,dy,dz=r.origin.x-pivotPos.x+r.attachBias.x,r.origin.y-pivotPos.y+r.attachBias.y,r.origin.z-pivotPos.z+r.attachBias.z
            local yaw=attachDegrees and math.deg(r.heading) or r.heading
            call("ENTITY::FREEZE_ENTITY_POSITION","h,b->",r.h,false)
            local ok=call("ENTITY::ATTACH_ENTITY_TO_ENTITY","h,h,i32,v3,v3,b,b,b,b,i32->",r.h,pivot,-1,dx,dy,dz,0,0,yaw,false,false,false,true,2)
            if not ok then restoreFormation("attachment native rejected");return end
            attachPhase="verify";attachWait=0;return
        end
        attachWait+=math.clamp(dt,0,.15);if attachWait<.22 then return end
        local op,x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",r.h,true)
        local oh,hd=call("ENTITY::GET_ENTITY_HEADING","h->f32",r.h)
        local oa,yes=call("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY","h,h->b",r.h,pivot)
        local dist=(op and type(x)=="number" and type(y)=="number" and type(z)=="number") and R.dist(R.v(x,y,z),r.origin) or math.huge
        local err=(oh and type(hd)=="number") and math.abs((hd-r.heading+math.pi)%(2*math.pi)-math.pi) or math.huge
        -- Native attachment offsets are measured relative to the parent
        -- skeleton origin, not necessarily GET_ENTITY_COORDS. Measure the
        -- resulting error, compensate it, and retry within strict bounds.
        if oa and yes==true and err<=.28 and dist>.055 and dist<=.55 and r.attachRetries<2 then
            local delta=R.sub(r.origin,R.v(x,y,z));local bias=R.add(r.attachBias,delta)
            if R.norm(bias)<=.55 then
                r.attachBias=bias;r.attachRetries+=1
                host.log(string.format("Attachment %d offset correction %d: dx=%.3f dy=%.3f dz=%.3f",attached+1,r.attachRetries,delta.x,delta.y,delta.z))
                call("ENTITY::DETACH_ENTITY","h,b,b->",r.h,true,true)
                call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET","h,v3,b,b,b,f32->",r.h,r.origin.x,r.origin.y,r.origin.z,false,false,false,0)
                call("ENTITY::SET_ENTITY_HEADING","h,f32->",r.h,r.heading)
                attachPhase="attach";return
            end
        end
        if not oa or yes~=true or dist>.20 or err>.28 then
            host.log(string.format("Attachment %d rejected: attached=%s pos=%.3f heading=%.3f",attached+1,tostring(yes),dist,err))
            if attached==0 and not attachDegrees and oa and yes==true and dist<=.20 then
                call("ENTITY::DETACH_ENTITY","h,b,b->",r.h,true,true)
                call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET","h,v3,b,b,b,f32->",r.h,r.origin.x,r.origin.y,r.origin.z,false,false,false,0)
                call("ENTITY::SET_ENTITY_HEADING","h,f32->",r.h,r.heading)
                attachDegrees=true;attachPhase="attach";return
            end
            restoreFormation("pivot did not preserve formation");return
        end
        -- Seed subsequent actors with the measured parent-origin correction.
        -- Per-actor calibration still validates each individual attachment.
        if attached==0 or dist<.075 then pivotBias=r.attachBias end
        -- Attachment creation may reactivate ambient behaviour. Reapply the
        -- lock AFTER verifying the native attachment, not only before it.
        if not isBorrowed(r.h) then
            suppress(r.h);clearGesture(r.h)
            call("PED::SET_PED_KEEP_TASK","h,b->",r.h,true)
        end
        attached+=1;attachPhase="attach";host.log(string.format("Attached %d/%d; root error %.3f m, heading %.3f rad",attached,#rigs,dist,err));return
    end
    if stage=="pivot_check" then
        if acc<.35 then return end;acc=0
        if not sweepPose(nil) then director:stop("pivot check pose failed");return end
        if stageAge<.8 then return end
        local avg,max=measure();if not avg or not max then return end;host.log(string.format("Shared pivot grip mean=%.3f m max=%.3f m",avg,max))
        regripRounds+=1
        if avg<(crowd and .21 or .16) and max<(crowd and .58 or .33) then regripGood+=1 end
        if regripGood>=2 then
            stage="rotate";motionTime=0;acc=0;badGrip=0;updateCount=0;report=0;gestureCursor=1;gestureCount=0;refreshCount=0
            host.log("All actors verified on shared pivot; single-transform rotation started.");return
        end
        if regripRounds>=4 then
            stage="pivot_regrip";stageAge=0;acc=0;regripIdx=1;regripRetry=0
            host.log("Pivot preserved; recapturing actual attached shoulder bases before retrying contact.")
        end
        return
    end
    if stage=="pivot_regrip" then
        if acc<.12 then return end;acc=0
        local r=rigs[regripIdx]
        if r then
            if not isBorrowed(r.h) then suppress(r.h);clearGesture(r.h) end
            local left,right=chain(r.h,"l",false),chain(r.h,"r",false)
            -- Keep the solved previous pose alive while scanning the others.
            if not batch(r,false,nil) then director:stop("regrip pose refresh failed");return end
            if left and right then r.scannedLeft=left;r.scannedRight=right;regripIdx+=1;regripRetry=0
            else regripRetry+=1 end
            if regripRetry>=3 then stage="hold";menuNote="Could not recalibrate; stop and retry.";menuOpen=true;host.log("Holding visible circle; attached bone scan unavailable.");return end
            -- Refresh every other actor while the slower scan progresses.
            if regripIdx%3==0 or crowd then if not sweepPose(nil) then director:stop("scan refresh failed");return end end
            return
        end
        for _,other in ipairs(rigs) do other.oldLeft=other.left;other.oldRight=other.right;other.left=other.scannedLeft;other.right=other.scannedRight end
        local previousLinks=links
        local solved=assign(false)

        if not solved then
            for _,other in ipairs(rigs) do other.left=other.oldLeft;other.right=other.oldRight end;links=previousLinks
            stage="hold";menuNote="Grip unreachable; stop and try again.";menuOpen=true;host.log("Holding visible circle after regrip solve refused.");return
        end
        regripRounds=0;regripGood=0;scheduleSolve("pivot_calibrate","attached regrip batch rejected");host.log("Attached shoulder geometry prepared; calibrating actual palm gap.");return
    end
    if stage=="pivot_calibrate" then
        if acc<.45 then return end;acc=0
        local avg,max=measure();if not avg or not max then return end;host.log(string.format("Attached grip recalibration %d: mean=%.3f m max=%.3f m",regripRounds,avg,max))
        if avg<(crowd and .22 or .17) and max<(crowd and .60 or .38) then regripGood+=1 else regripGood=0 end
        if regripGood>=2 then
            stage="rotate";motionTime=0;acc=0;badGrip=0;updateCount=0;report=0;gestureCursor=1;gestureCount=0;refreshCount=0
            host.log("Recalibrated shared pivot; single-transform rotation started.");return
        end
        if regripRounds>=6 then stage="hold";menuNote="Grip still unstable; stop and retry.";menuOpen=true;host.log("Holding visible circle after final contact check; no deletion.");return end
        for _,l in ipairs(links) do
            if l.p and l.q then for _,c in ipairs({l.ar,l.bl}) do
                local actual=c==l.ar and l.p or l.q
                local delta=R.mul(R.sub(l.target,actual),.30)
                local corr=R.add(c.correction or R.v(0,0,0),delta);local n=R.norm(corr)
                c.correction=n>.16 and R.mul(corr,.16/n) or corr
            end end
        end
        regripRounds+=1;scheduleSolve("pivot_calibrate","attached calibration rejected");return
    end
    if stage=="hold" then if acc>=.5 then acc=0;sweepPose(nil) end;return end
    if stage=="rotate" then
        motionTime+=math.clamp(dt,0,.12)
        -- Called on every game frame: do not discard accumulated delta at a 20 Hz boundary.
        acc=0;updateCount+=1
        -- The Moldovan phrase advances, pauses for inward/back steps, and
        -- briefly reverses. A single pivot keeps the formation synchronized.
        local angle=Choreo.angle(activeStyle,motionTime,activeBpm,activeRadius)
                if not pivot or not exists(pivot) then director:stop("pivot lost during dance");return end
        call("ENTITY::SET_ENTITY_HEADING","h,f32->",pivot,angle%(2*math.pi))
        -- One actor per tick keeps the sweep cheap. Clear any secondary task
        -- even when the gesturing query is false (other idle layers exist).
        local lock=rigs[gestureCursor]
        if lock and exists(lock.h) and not isBorrowed(lock.h) then
            local ok,gesturing=call("PED::IS_PED_GESTURING","h->b",lock.h)
            if ok and gesturing==true then gestureCount+=1 end
            clearGesture(lock.h)
            if refreshCount%2==0 then suppress(lock.h) end
        end
        gestureCursor=gestureCursor%#rigs+1
        if gestureCursor==1 then refreshCount+=1 end
        if not sweepPose(motionTime/cycleDuration) then director:stop("pose rejected during rotation");return end
        if report>=2 then
            if borrowedActive and borrowedHandle then
                local ok,linked=call("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY","h,h->b",borrowedHandle,pivot)
                if not ok or linked~=true then director:stop("player detached; released safely");return end
            end
            local avg,max=measure();if not avg or not max then return end;local sec=report;report=0;host.log(string.format("Rotating grip mean=%.3f m max=%.3f m cadence=%.1f updates/s gestures=%d",avg,max,updateCount/sec,gestureCount));updateCount=0;gestureCount=0
            if avg>(crowd and .38 or .33) or max>(crowd and 1.15 or 1.0) then badGrip+=1 else badGrip=0 end
            if badGrip>=3 then stage="hold";host.log("Ring paused: persistent grip drift beyond tolerance.") end
        end
    end
end
local keys:any={}
local function pressed(k:number):boolean
    local down=vise.input.is_down(k)
    local edge=down and not keys[k];keys[k]=down
    return edge
end
local held=false
local bandState="unavailable";local bandPoll=0;local bandVolume=200;local bandAudio="idle";local stationName="Auto (casti)"
local function refreshBand()
    bandState="unavailable"
    if not vise.exports or not vise.exports.has or not vise.exports.call then return end
    local ok,s,_,v,ar,sn=pcall(function()
        if vise.exports.has("hora.band.status") then return vise.exports.call("hora.band.status") end
        return "unavailable"
    end)
    if ok and type(s)=="string" then bandState=s end
    if ok and type(v)=="number" then bandVolume=v end
    if ok and type(ar)=="string" then bandAudio=ar end
    if ok and type(sn)=="string" then stationName=sn end
end
local function toggleBand()
    refreshBand()
    if bandState=="unavailable" then menuNote="Stage module unavailable.";return end
    if bandState=="draining" then menuNote="Stage cleanup in progress.";return end
    local ok,accepted=pcall(vise.exports.call,"hora.band.toggle")
    if ok and accepted==true then menuOpen=false;menuNote="Stage command sent." else menuNote="Stage command refused. Retry." end
end
local function menuAction(delta:number)
    local idle=director.state=="idle" and not pivotRequest
    if menuRow==1 then
        if director.state~="idle" then director:stop("manual");reset();menuNote="Hora stopped.";menuOpen=false
        elseif not idle then menuNote="Previous actors still cleaning up."
        elseif native.resolve("PED::GET_PED_BONE_COORDS") and host.customReady() then
            reset();activeStyle=chosenStyle;activeBpm=chosenBpm;activeRadius=Choreo.radius(chosenCount)
            crowd=chosenCount>12
            poseOptions.ttl_ms=crowd and 4500 or 1800
            cycleDuration=Choreo.duration(activeStyle,activeBpm);cycleSamples=crowd and (activeStyle==1 and 60 or 32) or (activeStyle==1 and 144 or 48)
            if chosenCast~=1 then
                local h=currentPlayer();if not h then menuNote="Current player unavailable.";return end
                local okAttached,alreadyAttached=call("ENTITY::IS_ENTITY_ATTACHED","h->b",h)
                if not okAttached or alreadyAttached==true then menuNote="Use a free, on-foot protagonist.";return end
                borrowedHandle=h
                if chosenCast==3 then
                    -- Query the actual CModelInfo model from the other
                    -- character's read-only PersChar config. The catalog
                    -- player_jason/player_lucia keys are story identifiers,
                    -- not the actual model keys accepted by tracked spawning.
                    local ok,identity=call("PLAYER::_GET_PLAYER_CHARACTER_HASH","i32->u32",0)
                    local target=0
                    if ok and identity==0x072B3FF4 then target=0xD058819F
                    elseif ok and identity==0xD058819F then target=0x072B3FF4
                    else borrowedHandle=nil;menuNote="Story protagonist could not be identified.";host.log("Story identity unavailable: "..tostring(identity));return end
                    local om,model=call("PERSCHAR::_GET_PERSCHAR_MODEL_NAME","u32->u64",target)
                    if not om or type(model)~="string" or model=="0x0000000000000000" then
                        borrowedHandle=nil;menuNote="Other protagonist model unavailable.";host.log("PersChar model read failed: "..tostring(model));return
                    end
                    activeGuest=model
                    host.log("Other protagonist copy: "..(target==0x072B3FF4 and "Jason" or "Lucia").." with resolved model "..model)
                end
            end
            director=Core.new(host,{count=chosenCount,radius=activeRadius,forward=borrowedHandle and activeRadius or math.max(6.5,activeRadius+2.5),borrowed=borrowedHandle})
            if director:start(true) then menuOpen=false;menuNote="Preparing the circle..." else menuNote="Stand on flat sand, on foot." end
        else menuNote="Rig API unavailable." end
    elseif menuRow==6 then toggleBand()
    elseif menuRow==7 then
        if vise.exports and vise.exports.has and vise.exports.has("hora.band.volume") then
            local ok,v=pcall(vise.exports.call,"hora.band.volume",delta*5)
            if ok and type(v)=="number" then bandVolume=v;menuNote="Stage speakers: "..v.."%" end
        else menuNote="Stage volume unavailable." end
    elseif menuRow==8 then
        if vise.exports and vise.exports.has and vise.exports.has("hora.band.station") then
            local ok,n=pcall(vise.exports.call,"hora.band.station",delta)
            if ok and type(n)=="string" then stationName=n;menuNote="Stage radio: "..n end
        else menuNote="Stage radio unavailable." end
    elseif menuRow==9 then menuNote="HOME previous | END next | PAUSE play/pause"
    elseif menuRow==10 then menuOpen=false
    elseif not idle then menuNote="Stop the circle before changing settings."
    elseif menuRow==2 then chosenCount=math.clamp(chosenCount+delta,4,50)
    elseif menuRow==3 then chosenStyle=(chosenStyle-1+delta)%2+1;chosenBpm=chosenStyle==1 and 145 or 115
    elseif menuRow==4 then chosenBpm=math.clamp(chosenBpm+delta*5,90,170)
    elseif menuRow==5 then chosenCast=(chosenCast-1+delta)%3+1 end
end
vise.on_tick(function(dt:number)
    if not native.available() then return end
    local endEdge=pressed(0x23)
    local emergency=endEdge and vise.input.is_down(0x11) and vise.input.is_down(0x10) -- Ctrl+Shift+End
    if emergency and borrowedActive then
        if borrowedHandle then host.stopCustom(borrowedHandle) end
        director:stop("player emergency release");reset();menuOpen=false;return
    end
    local down=vise.input.is_down(0x11) and vise.input.is_down(0x10) and vise.input.is_down(0x49)
    if down and not held then menuOpen=not menuOpen;menuRow=1;menuNote="Select with arrows, Enter to apply.";if menuOpen then refreshBand() end end
    held=down
    local up,dn,left,right,enter,back,esc=pressed(0x26),pressed(0x28),pressed(0x25),pressed(0x27),pressed(0x0D),pressed(0x08),pressed(0x1B)
    local pageUp,pageDown=pressed(0x21),pressed(0x22)
    if menuOpen then
        bandPoll+=dt;if bandPoll>=.3 then bandPoll=0;refreshBand() end
        if pageUp and menuRow==2 then menuAction(5)
        elseif pageDown and menuRow==2 then menuAction(-5)
        elseif back or esc then menuOpen=false
        elseif up then menuRow=(menuRow-2)%10+1
        elseif dn then menuRow=menuRow%10+1
        elseif enter then menuAction(1)
        elseif left and ((menuRow>=2 and menuRow<=5) or menuRow==7 or menuRow==8) then menuAction(-1)
        elseif right and ((menuRow>=2 and menuRow<=5) or menuRow==7 or menuRow==8) then menuAction(1) end
    end
    -- Ordinary Lua errors must release the borrowed player immediately.
    local guestBefore=activeGuest
    local wasActive=director.state~="idle"
    local ok,why=pcall(function() director:tick(dt);tick(dt) end)
    if ok and guestBefore and wasActive and director.state=="idle" and string.find(director.abortReason or "","spawn",1,true) then
        menuOpen=true;menuNote="Partner spawn refused by engine. Retry.";menuRow=1
        activeGuest=nil;guestRequest=nil;borrowedHandle=nil
    end
    if not ok then
        host.log("Dance callback failed: "..tostring(why))
        if borrowedActive and borrowedHandle then host.stopCustom(borrowedHandle) end
        director:stop("script error");reset();menuNote="Dance stopped safely.";menuOpen=true
    end
end)
if vise.ui and vise.ui.on_hud then
    vise.ui.on_hud(function()
        if not menuOpen and (not crowd or director.state=="idle" or stage=="rotate" or stage=="hold") then return end
        local w,h=vise.ui.viewport_size();if not w or not h or w<=0 or h<=0 then return end
        local ui=vise.ui;local scale=math.clamp(h/900,.75,1.25)
        local x,y=math.max(18,w*.035),math.max(18,h*.07)
        local width=math.min(w*.58,520*scale);local rh=39*scale;local height=531*scale
        local function rect(a:number,b:number,c:number,d:number,r:number,g:number,bl:number,alpha:number) ui.draw_rect(a,b,c,d,r,g,bl,alpha,0) end
        local function txt(a:number,b:number,t:string,r:number,g:number,bl:number) ui.draw_text(a,b,t,r,g,bl,1) end
        if not menuOpen then
            rect(x,y,width,58*scale,.025,.04,.055,.93)
            txt(x+12*scale,y+8*scale,"HORA FESTIVAL | "..tostring(#director.actors).."/"..chosenCount.." joining",1,.89,.53)
            txt(x+12*scale,y+30*scale,stage.." | rig "..#rigs.." | keys "..math.min(cacheActor,#rigs).." | attached "..attached,.7,.85,.9)
            return
        end
        rect(x,y,width,height,.025,.04,.055,.96);rect(x,y,width*.34,4*scale,.06,.36,.83,1)
        rect(x+width*.34,y,width*.33,4*scale,.98,.80,.10,1);rect(x+width*.67,y,width*.33,4*scale,.87,.10,.20,1)
        txt(x+16*scale,y+16*scale,"H O R A  /  V I C E  C I T Y",1,.89,.53)
        txt(x+16*scale,y+41*scale,"FESTIVAL STUDIO  |  v0.9.6",.63,.78,.85)
        local live=director.state~="idle"
        local rows={{live and "Opreste hora" or "Porneste hora",live and stage or "START"},{"Dansatori",tostring(chosenCount)},{"Coregrafie",styleNames[chosenStyle]},{"Tempo",tostring(chosenBpm).." BPM"},{"Participare",castNames[chosenCast]},{bandState=="idle" and "Porneste scena" or (bandState=="unavailable" and "Scena indisponibila" or (bandState=="draining" and "Curatare scena" or "Opreste scena")),bandState=="live" and "LIVE" or (bandState=="building" and "LOADING" or (bandState=="draining" and "WAIT" or (bandState=="idle" and "START" or "OFF")))},{"Volum scena",tostring(bandVolume).."% / "..bandAudio},{"Radio scena",stationName},{"Melodii","HOME / END / PAUSE"},{"Inchide meniul","BACK"}}
        for i,row in ipairs(rows) do
            local ry=y+72*scale+(i-1)*rh
            if i==menuRow then rect(x+8*scale,ry,width-16*scale,rh-3*scale,.14,.31,.38,.96) end
            txt(x+18*scale,ry+9*scale,row[1],1,.96,.89)
            txt(x+width*.40,ry+9*scale,row[2],.97,.80,.40)
        end
        txt(x+14*scale,y+height-54*scale,menuNote,.73,.83,.88)
        txt(x+14*scale,y+height-31*scale,"UP/DOWN select | LEFT/RIGHT change",.67,.75,.80)
        txt(x+14*scale,y+height-15*scale,"ENTER apply | BACKSPACE close | Ctrl+Shift+I",.67,.75,.80)
    end)
end
vise.on_unload(function(reason) if reason~="shutdown" and native.available() then director:unload();clearPivot();if pivotRequest then host.release(pivotRequest);pivotRequest=nil end end end)
host.log("v0.9.6 Hora Studio ready: Ctrl+Shift+I opens the festival menu. Stop U/H/J first.")
