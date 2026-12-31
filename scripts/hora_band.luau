--!strict
-- Hora Festival Stage v0.9.6 experimental. Independent of the circle director.
-- Ctrl+Shift+B toggles the stage 25 m ahead, facing the player.
local Layout=require("hora_stage_layout")
local R=require("hora_rig")
local StageRadio=require("hora_stage_radio")
local native=vise.native
-- Real catalog stock pieces, priority for rectangular flat plywood stacks.
local DECK_MODELS={
    {model="0x6C0DA6B3A572B265",name="plywood_stack_01a"}, -- vise-validate: model-hash
    {model="0xCF44281CABEE0D45",name="plywood_stack_02a"}, -- vise-validate: model-hash
    {model="0xBCDAC17BB631FF2D",name="pallet_pile_01a"}, -- vise-validate: model-hash
    {model="0xC0D0D83948C1A80A",name="pallet_pile_01b"}, -- vise-validate: model-hash
    {model="0x38998D629DA1AB62",name="pallet_pile_02a"}, -- vise-validate: model-hash
    {model="0xBF3498F646051A87",name="pallet_stack_01a"}, -- vise-validate: model-hash
    {model="0xDFEAA99A9CE42E87",name="platform_01a"}, -- vise-validate: model-hash
}
local deckChoice=1
local CAST={"0x005EECF9D1881384","0xB54CFC21ABEA6939","0x885AFD55813398D7"} -- vise-validate: model-hash
local function call(name:string,sig:string,...:any):(boolean,...any) return pcall(native.call,name,sig,...) end
local function log(s:string) vise.log("[HoraBand] "..s) end
local function player():string?
    local ok,h=call("PLAYER::PLAYER_PED_ID","->h");if ok and type(h)=="string" and native.handle_valid(h) then return h end;return nil
end
local function exists(h:any):boolean
    if type(h)~="string" or not native.handle_valid(h) then return false end
    local ok,v=call("ENTITY::DOES_ENTITY_EXIST","h->b",h);return ok and v==true
end
local function getpos(h:string):any
    local ok,x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
    if ok and type(x)=="number" and type(y)=="number" and type(z)=="number" and x==x and y==y and z==z then return R.v(x,y,z) end;return nil
end
local function ground(x:number,y:number,z:number):number?
    local b,n=buffer.create(4),buffer.create(16)
    local ok,v=call("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD","v3,buf,buf->b",x,y,z+2,b,n)
    if not ok or not v then return nil end
    local gz,nz=buffer.readf32(b,0),buffer.readf32(n,8)
    if gz~=gz or math.abs(gz)>2700 or nz~=nz or nz<.82 then return nil end;return gz
end
local function bounds(model:string):any
    local lo,hi=buffer.create(16),buffer.create(16)
    local ok=call("MISC::GET_MODEL_DIMENSIONS","u64,buf,buf->",model,lo,hi)
    if not ok then return nil end
    local function read(b:buffer):any return R.v(buffer.readf32(b,0),buffer.readf32(b,4),buffer.readf32(b,8)) end
    return Layout.bounds(read(lo),read(hi))
end
local state="idle"; local anchor:any=nil;local surface=0;local deck=false;local plan:{any}={};local index=1;local pending:any=nil
local owned:{string}={};local props:any={};local band:{any}={};local elapsed=0;local liveTime=0;local cursor=1;local acc=0;local status=""
local function remove(h:string)
    if h==player() or not exists(h) then return end
    if vise.anim and vise.anim.pose and vise.anim.pose.clear then pcall(vise.anim.pose.clear,h) end
    call("ENTITY::FREEZE_ENTITY_POSITION","h,b->",h,false)
    local b=buffer.create(16);buffer.writestring(b,0,h,16)
    call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",h,true,true)
    call("ENTITY::DELETE_ENTITY","buf->",b)
end
local speakerVolume=200;local selectedStation=1
-- IDs are the user's existing Custom Radio station slots (2,3,4), not music URLs.
local stationNames={"Auto (casti)","YouTube 1","YouTube 2","YouTube 3","Oprit"}
local function preferredStation():number?
    if selectedStation==1 then return nil end
    if selectedStation==5 then return 0 end
    return vise.joaat("VIP_RADIO_CUSTOM"..tostring(selectedStation))
end
local volumeDirty=true;local volumeTimer=0;local lastVolEmitter:any=nil;local probeState=""
local function applyVolume(h:string):boolean
    if not exists(h) then return false end
    local ok,v=call("AUDIO::_SET_ENTITY_RADIO_VOLUME","h,f32,b->b",h,speakerVolume/100,false)
    return ok and v==true
end
local radio=StageRadio.new({
    selected=function()
        local ok,s=call("AUDIO::_GET_PLAYER_RADIO_STATION_HASH","->u32")
        local oo,on=call("AUDIO::_GET_LOCAL_PLAYER_RADIO_IS_ON","->b")
        if not ok or not oo or type(s)~="number" or s==0 or s==0x077E9145 then return nil,false end
        return s,on==true
    end,
    tune=function(h:string,station:number):boolean
        if not exists(h) then return false end
        local ok,on=call("AUDIO::_TURN_ENTITY_RADIO_ON","h,b->b",h,true)
        local tuned,result=call("AUDIO::_CHANGE_ENTITY_RADIO_STATION","h,u32,b,b->b",h,station,true,false)
        local accepted=ok and on==true and tuned and result==true
        if not accepted then call("AUDIO::_TURN_ENTITY_RADIO_OFF","h,b->b",h,true) end
        probeState=""
        if accepted then volumeDirty=true;local v=applyVolume(h);log("Radio probe accepted; volume "..speakerVolume.."% result="..tostring(v)) end
        return accepted
    end,
    confirm=function(h:string,station:number):boolean
        if not exists(h) then return false end
        local a,tuned=call("AUDIO::_GET_ENTITY_TUNED_RADIO_STATION","h->u32",h)
        local c,active=call("AUDIO::_GET_ENTITY_RADIO_STATION","h->u32",h)
        local b,on=call("AUDIO::_GET_ENTITY_RADIO_IS_ON","h,b->b",h,false)
        local d,audible=call("AUDIO::_GET_ENTITY_RADIO_IS_ON","h,b->b",h,true)
        local stateLine=string.format("wanted=%s tuned=%s active=%s on=%s audible=%s",tostring(station),tostring(tuned),tostring(active),tostring(on),tostring(audible))
        if probeState~=stateLine then probeState=stateLine;log("Radio state "..stateLine) end
        -- Some speaker emitters report active station, not the vehicle-style tuned flag.
        -- Only acknowledge the exact selected hash, never an arbitrary station.
        return (c and active==station) or (a and tuned==station and ((b and on==true) or (d and audible==true)))
    end,
    off=function(h:string) if exists(h) then call("AUDIO::_TURN_ENTITY_RADIO_OFF","h,b->b",h,true) end end,
    mute=function():boolean return call("AUDIO::_TURN_LOCAL_PLAYER_RADIO_OFF","b->",true) end,
    restore=function() local ok,v=call("AUDIO::_TURN_PLAYER_RADIO_ON","b->b",true);log("Restore headphone radio: "..tostring(ok and v==true)) end,
    log=log,
})
local function cleanup(reason:string)
    radio:stop()
    for i=#owned,1,-1 do remove(owned[i]) end
    table.clear(owned);table.clear(props);table.clear(band);table.clear(plan);index=1;anchor=nil;elapsed=0
    state=pending and "draining" or "idle";status="Stage stopped: "..reason;log(status)
end
local function configure(h:string,p:any):boolean
    if h==player() or not exists(h) then return false end
    if not call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",h,true,true) then return false end
    call("ENTITY::FREEZE_ENTITY_POSITION","h,b->",h,true)
    if not call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET","h,v3,b,b,b,f32->",h,p.x,p.y,p.z,false,false,false,0) then return false end
    call("ENTITY::SET_ENTITY_HEADING","h,f32->",h,p.heading)
    call("ENTITY::SET_ENTITY_VISIBLE","h,b->",h,true)
    return true
end
local function queue(item:any,p:any):boolean
    local ok,id
    if item.role then ok,id=call("VISE::_CREATE_PED_TRACKED","u64,v3,f32->u32",item.model,p.x,p.y,p.z,p.heading)
    else ok,id=call("VISE::_CREATE_OBJECT_TRACKED","u64,v3,b->u32",item.model,p.x,p.y,p.z,false) end
    if ok and type(id)=="number" and id>0 then pending={id=id,item=item,p=p,elapsed=0};return true end
    log("Spawn refused: "..item.key);return false
end
local function addBandPlan()
    for _,p in ipairs(Layout.plan()) do table.insert(plan,p) end
    table.insert(plan,{key="singer",role="singer",model=CAST[1],x=0,y=-.45,instrument="mic"})
    table.insert(plan,{key="pianist",role="pianist",model=CAST[2],x=-2.15,y=.95,instrument="keys"})
    table.insert(plan,{key="drummer",role="drummer",model=CAST[3],x=2.1,y=1.3,instrument="drums"})
end
local function nextDeck()
    while deckChoice<=#DECK_MODELS do
        local m=DECK_MODELS[deckChoice];deckChoice+=1
        status="Testing deck: "..m.name
        if queue({key="deck_probe",model=m.model,name=m.name},Layout.world(anchor,0,0,anchor.z+.1)) then return end
    end
    log("All deck candidates unavailable/unsuitable")
    if anchor and (anchor.relief or 0)>.24 then cleanup("No raised platform fits this slope");return end
    addBandPlan();status="No suitable deck; ground-level band."
end
local function start()
    local h=player();if not h then return end
    local ok,foot=call("PED::IS_PED_ON_FOOT","h->b",h);if not ok or not foot then status="Stand on foot on open sand.";log(status);return end
    local p=getpos(h);local oh,heading=call("ENTITY::GET_ENTITY_HEADING","h->f32",h)
    if not p or not oh or type(heading)~="number" then return end
    -- A raised deck can level modest beach slopes. Search nearby spots rather
    -- than rejecting the entire beach for a few cm of height variation.
    local a:any=nil;local best=math.huge
    for _,o in ipairs({{0,25},{0,20},{-4,25},{4,25},{0,16},{0,29},{-4,20},{4,20}}) do
        local c=Layout.world({x=p.x,y=p.y,heading=heading},o[1],o[2],p.z)
        local z=ground(c.x,c.y,p.z)
        if z then
            local lo,hi=z,z;local valid=true
            for _,x in ipairs({-4,0,4}) do for _,y in ipairs({-2.5,0,2.5}) do
                local w=Layout.world(c,x,y,z);local g=ground(w.x,w.y,z)
                if not g then valid=false else lo=math.min(lo,g);hi=math.max(hi,g) end
            end end
            if valid then
                local spread=hi-lo;local score=spread+.025*math.abs(o[2]-25)+.025*math.abs(o[1]);log(string.format("Site %.0fm forward %.0fm side; relief %.2fm",o[2],o[1],spread))
                if spread<=1.25 and score<best then best=score;c.z=hi-.08;c.relief=spread;c.low=lo;a=c end
                if spread<=.25 then break end
            end
        end
    end
    if not a then anchor=nil;status="No safe beach site within 29 m.";log(status);return end
    anchor=a;surface=a.z;deck=false;index=1;elapsed=0;liveTime=0;cursor=1;acc=0;state="building";status="Loading platform..."
    log(string.format("Selected site relief %.2fm; compensated raised deck",a.relief))
    deckChoice=1;nextDeck()
end
local function bone(h:string,name:string,x:number,y:number,z:number):any
    local ok,a,b,c=call("PED::GET_PED_BONE_COORDS","h,u32,v3->v3",h,vise.joaat(name),x,y,z)
    if ok and type(a)=="number" and type(b)=="number" and type(c)=="number" and a==a and b==b and c==c then return R.v(a,b,c) end;return nil
end
local function frame(h:string,name:string):any
    local p=bone(h,name,0,0,0);local x=bone(h,name,.06,0,0);local y=bone(h,name,0,.06,0);local z=bone(h,name,0,0,.06)
    if not p or not x or not y or not z then return nil end
    local q=R.basis(R.sub(x,p),R.sub(y,p),R.sub(z,p));return q and {p=p,q=q} or nil
end
local function chain(h:string,s:string):any
    local pre="skel_"..s.."_";local names={pre.."upperarm",pre.."forearm",pre.."hand"}
    local a,b,c,d=frame(h,pre.."clavicle"),frame(h,names[1]),frame(h,names[2]),frame(h,names[3])
    if not a or not b or not c or not d then return nil end
    local l1,l2=R.dist(b.p,c.p),R.dist(c.p,d.p);if l1<.1 or l2<.1 or l1>.8 or l2>.8 then return nil end
    return {parent=a,first=b,mid=c,last=d,names=names}
end
local function preparePed(h:string,item:any,p:any)
    call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h,b->",h,true)
    call("TASK::CLEAR_PED_TASKS","h,b->",h,true)
    call("TASK::TASK_STAND_STILL","h,i32->",h,600000)
    call("PED::SET_PED_CAN_PLAY_AMBIENT_ANIMS","h,b->",h,false)
    call("PED::SET_PED_CAN_PLAY_GESTURE_ANIMS","h,b,i32->",h,false,0)
    call("PED::SET_PED_CAN_PLAY_AMBIENT_BASE_ANIMS","h,b->",h,false)
    call("PED::SET_PED_CAN_ARM_IK","h,b->",h,false)
    call("PED::SET_PED_CAN_HEAD_IK","h,b->",h,false)
    call("TASK::CLEAR_PED_SECONDARY_TASK","h->",h)
    table.insert(band,{h=h,item=item,p=p,warm=0});log("Musician spawned: "..item.key)
end
local function complete(h:string,item:any,p:any)
    table.insert(owned,h)
    if item.key=="deck_probe" then
        local d=bounds(item.model);local lay=Layout.deck(d)
        if d then log(string.format("Deck %s bounds %.2f x %.2f x %.2f",item.name,d.max.x-d.min.x,d.max.y-d.min.y,d.max.z-d.min.z)) else log("Deck bounds unavailable: "..item.name) end
        if lay then
            local t=lay.tiles[1];local w=Layout.world(anchor,t.x,t.y,anchor.z+t.z)
            if configure(h,w) then
                deck=true;surface=anchor.z+lay.h;log(string.format("Stage %s %.2fx%.2f m, %d tiles, %.2f m high",item.name,lay.w,lay.l,#lay.tiles,lay.h))
                for i=2,#lay.tiles do local part=lay.tiles[i];table.insert(plan,{key="tile"..i,model=item.model,x=part.x,y=part.y,z=anchor.z+part.z,tile=true}) end
                -- On the downhill edge stack extra foundation pieces beneath
                -- the horizontal deck. No performer or prop follows the slope.
                local moduleH=lay.h/lay.layers;local n=math.floor(#lay.tiles/lay.layers);local supports=0
                for i=1,n do
                    local part=lay.tiles[i];local w=Layout.world(anchor,part.x,part.y,anchor.z)
                    local gz=ground(w.x,w.y,anchor.z)
                    if gz and anchor.z-gz>.14 then
                        local needed=math.min(4,math.ceil((anchor.z-gz)/moduleH))
                        for k=1,needed do
                            if supports>=24 then break end
                            supports+=1;table.insert(plan,{key="support"..supports,model=item.model,x=part.x,y=part.y,z=anchor.z+part.z-k*moduleH,tile=true})
                        end
                    end
                end
                log("Leveling foundation supports: "..supports)
            end
        end
        if not deck then remove(h);table.remove(owned);log("Deck rejected: "..item.name);nextDeck();return end
        addBandPlan();return
    end
    if item.role then
        if configure(h,p) then preparePed(h,item,p) else remove(h);table.remove(owned) end;return
    end
    if item.tile then
        if not configure(h,p) then remove(h);table.remove(owned);cleanup("platform tile failed") end;return
    end
    local d=bounds(item.model)
    if not d or d.max.x-d.min.x>4 or d.max.y-d.min.y>4 or d.max.z-d.min.z>4 then log("Prop bounds unavailable or oversized: "..item.key);remove(h);table.remove(owned);return end
    local floor=surface
    if item.support then local base=props[item.support];if not base then remove(h);table.remove(owned);return end;floor=base.top end
    local sign=item.flip and -1 or 1
    local w=Layout.world(anchor,item.x+sign*(d.min.x+d.max.x)*.5,item.y+sign*(d.min.y+d.max.y)*.5,floor-d.min.z)
    w.heading=(anchor.heading+(item.flip and 0 or math.pi))%(2*math.pi)
    if not configure(h,w) then remove(h);table.remove(owned);return end
    props[item.key]={h=h,x=item.x,y=item.y,top=floor+d.max.z-d.min.z,floor=floor,d=d};log(string.format("%s placed; height %.2f",item.key,d.max.z-d.min.z))
end
local function advance(dt:number)
    if pending then
        pending.elapsed+=dt
        local ok,st,h=call("VISE::_CREATE_RESULT","u32->i32,h",pending.id)
        if ok and st==1 then
            if pending.elapsed>14 and state~="draining" then cleanup("spawn wait exceeded; draining tracked request") end
            return
        end
        local q=pending;pending=nil;call("VISE::_CREATE_RELEASE","u32->",q.id)
        if state=="draining" then if ok and st==2 then remove(h) end;state="idle";return end
        if ok and st==2 and exists(h) and h~=player() then complete(h,q.item,q.p)
        elseif q.item.key=="deck_probe" then log("Deck model did not stream: "..q.item.name);nextDeck()
        elseif q.item.tile then cleanup("platform tile missing");return
        else log("Unavailable: "..q.item.key) end
        return
    end
    if state~="building" then return end
    local item=plan[index];if not item then
        if #band==0 then cleanup("No musicians streamed");return end
        state="live";status=string.format("Festival: %d musicians | %s",#band,deck and "raised stage" or "ground stage");log(status);return
    end
    index+=1;status="Building: "..item.key
    if item.role and not props[item.instrument] then return end
    if item.support and not props[item.support] then return end
    local p=Layout.world(anchor,item.x,item.y,item.z or surface+(item.role and .12 or .05))
    if not item.tile then p.heading=(anchor.heading+math.pi)%(2*math.pi) end
    if not queue(item,p) and item.tile then cleanup("platform tile refused") end
end
local function perform(a:any,t:number)
    if not exists(a.h) then return end
    if not a.l or not a.r then
        a.warm+=1;if a.warm<3 then return end
        local l=bone(a.h,"skel_l_foot",0,0,0);local r=bone(a.h,"skel_r_foot",0,0,0);local p=getpos(a.h)
        if l and r and p and not a.aligned then
            local dz=surface+.055-math.min(l.z,r.z);if math.abs(dz)<1.2 then p.z+=dz;p.heading=a.p.heading;configure(a.h,p) end
            a.aligned=true;return
        end
        a.l=chain(a.h,"l");a.r=chain(a.h,"r");if not a.l or not a.r then return end
        if not vise.anim or not vise.anim.pose or not vise.anim.pose.set_many then return end
    end
    local p=props[a.item.instrument];if not p then return end
    local h=a.p.heading;local forward=R.v(-math.sin(h),math.cos(h),0);local right=R.v(math.cos(h),math.sin(h),0)
    local pulse=t*2*math.pi*140/60
    local bones={}
    for i,c in ipairs({a.l,a.r}) do
        local side=i==1 and -1 or 1
        local goal:any
        if a.item.role=="singer" then
            if i==2 then local w=Layout.world(anchor,p.x,p.y+.10,math.min(p.top-.05,c.first.p.z+.16));goal=R.v(w.x,w.y,w.z)
            else goal=R.add(c.first.p,R.add(R.mul(forward,.30+.06*math.sin(pulse*.5)),R.add(R.mul(right,side*.26),R.v(0,0,-.22+.12*math.sin(pulse*.5))))) end
        else
            local wide=a.item.role=="pianist" and .32 or .28
            local x=p.x+side*wide+.045*math.sin(pulse+i);local y=p.y+.15
            local z=p.top+(a.item.role=="pianist" and .07+.02*math.sin(pulse*2+i) or .08+.18*(.5+.5*math.sin(pulse+i*math.pi)))
            z=math.clamp(z,c.first.p.z-.52,c.first.p.z+.15)
            local w=Layout.world(anchor,x,y,z);goal=R.v(w.x,w.y,w.z)
        end
        local result=R.limb(c,goal,R.add(R.mul(right,side),R.v(0,0,-.65)),true)
        if result then for k,name in ipairs({"first","mid","last"}) do bones[c.names[k]]={rot=result[name]} end end
    end
    if next(bones) then pcall(vise.anim.pose.set_many,a.h,bones,{weight=1,additive=false,ttl_ms=1200}) end
end
local held=false;local flash=0;local queued=false
-- Exported actions are latched; all native work stays on this script's tick.
if vise.exports and vise.exports.provide then
    vise.exports.provide("hora.band.status",function() return state,status,speakerVolume,radio.state,stationNames[selectedStation] end)
    vise.exports.provide("hora.band.station",function(delta:number)
        selectedStation=(selectedStation-1+math.clamp(delta,-1,1))%5+1
        log("Stage station selected: "..stationNames[selectedStation]);return stationNames[selectedStation]
    end)
    vise.exports.provide("hora.band.volume",function(delta:number)
        speakerVolume=math.clamp(speakerVolume+math.clamp(delta,-25,25),0,300);volumeDirty=true;return speakerVolume
    end)
    vise.exports.provide("hora.band.toggle",function()
        if state=="draining" or queued then return false end
        queued=true;return true
    end)
end
vise.on_tick(function(dt:number)
    if not native.available() then return end
    dt=math.clamp(dt,0,.15);flash=math.max(0,flash-dt)
    local key=vise.input.is_down(0x11) and vise.input.is_down(0x10) and vise.input.is_down(0x42)
    if (key and not held) or queued then queued=false;if state=="idle" then start() elseif state~="draining" then cleanup("manual") end;flash=6 end;held=key
    local ok,why=pcall(function()
        if state=="building" or state=="draining" then advance(dt);flash=2 end
        if state=="live" then
            liveTime+=dt;acc+=dt
            local targets={}
            for _,key in ipairs({"speaker_left","speaker_right","stage_radio","portable_radio"}) do if props[key] then table.insert(targets,props[key].h) end end
            if #targets>0 then radio:tick(dt,targets,preferredStation()) end
            volumeTimer+=dt
            if radio.emitter and (volumeDirty or lastVolEmitter~=radio.emitter or volumeTimer>1.5) then
                local ok=applyVolume(radio.emitter);if volumeDirty or lastVolEmitter~=radio.emitter then log("Stage volume "..speakerVolume.."%: "..tostring(ok)) end
                volumeDirty=false;volumeTimer=0;lastVolEmitter=radio.emitter
            end
            if acc>=.035 then acc=0;local a=band[cursor];if a then perform(a,liveTime) end;cursor=cursor%#band+1 end
            -- Two modest steady colored lights, only when this scene exists.
            if anchor and native.resolve("GRAPHICS::DRAW_LIGHT_WITH_RANGE") then
                for i,s in ipairs({-1,1}) do local w=Layout.world(anchor,3*s,0,surface+2.6)
                    call("GRAPHICS::DRAW_LIGHT_WITH_RANGE","v3,i32,i32,i32,f32,f32->",w.x,w.y,w.z,i==1 and 255 or 70,65,i==1 and 170 or 255,7.0,.85)
                end
            end
        end
    end)
    if not ok then log("Error: "..tostring(why));cleanup("script error");flash=6 end
end)
if vise.ui and vise.ui.on_hud then vise.ui.on_hud(function()
    if flash<=0 or status=="" then return end
    local w,h=vise.ui.viewport_size();if not w or not h then return end
    local x,y=w*.035,h*.13;vise.ui.draw_rect(x,y,490,62,.025,.04,.055,.92,0)
    vise.ui.draw_text(x+12,y+7,"HORA FESTIVAL / STAGE",1,.67,.87,1)
    vise.ui.draw_text(x+12,y+32,status,.90,.93,1,1)
end) end
vise.on_unload(function(reason)
    if reason~="shutdown" and native.available() then cleanup("unload");if pending then call("VISE::_CREATE_RELEASE","u32->",pending.id);pending=nil end end
end)
log("v0.9.6 ready: Hora Studio or Ctrl+Shift+B toggles independent stage. Stand on flat sand, 25 m clear ahead.")
