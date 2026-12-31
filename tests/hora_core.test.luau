local Core=require("../scripts/lib/hora_core")
local passed=0
local function test(name, fn)
    local ok,err=pcall(fn)
    if not ok then error(name..": "..tostring(err)) end
    passed+=1;print("PASS "..name)
end
local function near(a,b,epsilon) assert(math.abs(a-b)<(epsilon or 1e-5),tostring(a).." != "..tostring(b)) end
local function makeHost(opts)
    opts=opts or {}
    local active,queued,removed,released,started={},{},{},{},{}
    local log={};local nextID=0
    local h={
        player=function() if opts.unavailable then return nil end return opts.x or 0,opts.y or 0,0,0 end,
        ground=function(x,y,z) if opts.badGround then return nil end return z end,
        queue=function(i,p) if opts.refuse==i then return nil end nextID+=1;queued[nextID]={i=i,p=p};return nextID end,
        poll=function(id)
            local q=queued[id]
            if not q then return 0,nil end
            if opts.delay and not opts.ready then return 1,nil end
            if opts.fail==q.i then return 3,nil end
            local actor="ped-"..tostring(id);active[actor]=true
            return 2,actor
        end,
        release=function(id) table.insert(released,id);queued[id]=nil end,
        exists=function(a) return active[a]==true end,
        configure=function(a,p) return active[a]==true end,
        remove=function(a) assert(active[a],"never delete unrelated actor");active[a]=nil;table.insert(removed,a) end,
        customReady=function() return opts.custom==true end,
        startCustom=function(a) if opts.customFail==a then return false end table.insert(started,{"custom",a});return true end,
        stopCustom=function(a) end,
        startStock=function(a) table.insert(started,{"stock",a});return true end,
        log=function(s) table.insert(log,s) end,
    }
    return h,{active=active,queued=queued,removed=removed,released=released,started=started,log=log}
end
local function advance(d,n) for i=1,n do d:tick(.1) end end
test("eight equidistant inward-facing actors",function()
    local p=Core.formation(3,5,1,0,8,2.25,6.5)
    assert(#p==8)
    local cx,cy=3,11.5
    for i,pt in ipairs(p) do
        near(math.sqrt((pt.x-cx)^2+(pt.y-cy)^2),2.25)
        near(-math.sin(pt.heading),(cx-pt.x)/2.25)
        near(math.cos(pt.heading),(cy-pt.y)/2.25)
        local q=p[i%#p+1]
        near(math.sqrt((pt.x-q.x)^2+(pt.y-q.y)^2),2*2.25*math.sin(math.pi/8))
    end
end)
test("all custom dancers start together after tracked spawn",function()
    local h,s=makeHost({custom=true});local d=Core.new(h)
    assert(d:start(true));assert(not d:start(true))
    advance(d,120)
    assert(d.state=="dancing" and #s.started==8 and d.actualMode=="hora")
    assert(#s.released==8)
    d:stop();assert(d.state=="idle" and #s.removed==8)
end)
test("all-stock fallback when custom dictionary unavailable",function()
    local h,s=makeHost({custom=false});local d=Core.new(h)
    assert(d:start(true));advance(d,150)
    assert(d.state=="dancing" and d.actualMode=="stock" and #s.started==8)
end)
test("custom failure switches whole group to stock",function()
    local h,s=makeHost({custom=true,customFail="ped-4"});local d=Core.new(h)
    d:start(true);advance(d,130)
    assert(d.actualMode=="stock")
    local stock=0;for _,v in ipairs(s.started) do if v[1]=="stock" then stock+=1 end end
    assert(stock==8)
end)
test("unsuitable terrain queues no NPC",function()
    local h,s=makeHost({badGround=true});local d=Core.new(h)
    d:start();advance(d,20);assert(d.state=="idle" and next(s.queued)==nil and #s.removed==0)
end)
test("spawn failure cleans only owned actors",function()
    local h,s=makeHost({fail=4});local d=Core.new(h)
    d:start();advance(d,80);assert(d.state=="idle" and #s.removed==3 and #s.released==4)
end)
test("stop during pending request drains exact late actor",function()
    local opts={delay=true}
    local h,s=makeHost(opts);local d=Core.new(h)
    d:start();advance(d,10);assert(d.pending)
    d:stop();assert(d.state=="draining" and #s.released==0)
    opts.ready=true;advance(d,4);assert(d.state=="idle" and #s.removed==1 and #s.released==1)
end)
test("queue refusal leaves no active actor",function()
    local h,s=makeHost({refuse=3});local d=Core.new(h)
    d:start();advance(d,80);assert(d.state=="idle" and #s.removed==2)
end)
test("player leaves scene and only scene actors cleaned",function()
    local opts={custom=true};local h,s=makeHost(opts);local d=Core.new(h)
    d:start();advance(d,120);assert(d.state=="dancing")
    opts.x=45;advance(d,15);assert(d.state=="idle" and #s.removed==8)
end)
test("start requires available player",function()
    local h,s=makeHost({unavailable=true});local d=Core.new(h)
    assert(not d:start() and d.state=="idle")
end)
test("unload handles ready and pending exact actors",function()
    local opts={delay=true};local h,s=makeHost(opts);local d=Core.new(h)
    d:start();advance(d,10);opts.ready=true;d:unload()
    assert(d.state=="idle" and #s.removed==1 and #s.released==1)
end)
test("borrowed player is first slot and never deleted",function()
    local h,s=makeHost({custom=true});s.active.player=true
    local d=Core.new(h,{count=8,radius=1.48,forward=1.48,borrowed="player"})
    assert(d:start(true));near(d.points[1].x,0);near(d.points[1].y,0)
    advance(d,120);assert(d.state=="dancing" and d.actors[1]=="player" and #s.released==7)
    d:stop();assert(d.state=="idle" and s.active.player==true and #s.removed==7)
end)
test("spawn failure preserves borrowed player",function()
    local h,s=makeHost({custom=true,fail=4});s.active.player=true
    local d=Core.new(h,{count=8,radius=1.48,forward=1.48,borrowed="player"})
    d:start(true);advance(d,100);assert(d.state=="idle" and s.active.player==true and #s.removed==2)
end)
test("borrowed player survives pending spawn drain and unload",function()
    local opts={custom=true,delay=true};local h,s=makeHost(opts);s.active.player=true
    local d=Core.new(h,{count=8,radius=1.48,forward=1.48,borrowed="player"})
    d:start(true);advance(d,16);assert(d.pending and d.actors[1]=="player")
    d:stop();opts.ready=true;advance(d,4);assert(d.state=="idle" and s.active.player==true and #s.removed==1)
    d:unload();assert(s.active.player==true)
end)
test("borrowed player refuses stock fallback",function()
    local h,s=makeHost({custom=false});s.active.player=true
    local d=Core.new(h,{count=8,radius=1.48,forward=1.48,borrowed="player"})
    d:start(true);advance(d,140);assert(d.state=="idle" and s.active.player==true and #s.started==0)
end)
test("malformed spawn result cannot delete or duplicate player",function()
    local h,s=makeHost({custom=true});s.active.player=true
    h.poll=function(_) return 2,"player" end
    local d=Core.new(h,{count=8,radius=1.48,forward=1.48,borrowed="player"})
    d:start(true);advance(d,40);assert(d.state=="idle" and s.active.player and #s.removed==0)
end)
test("50-dancer festival generates and activates in slices",function()
    local h,s=makeHost({custom=true});local d=Core.new(h,{count=50,radius=1.133/(2*math.sin(math.pi/50)),forward=11.6})
    assert(d:start(true));local prev=0
    for _=1,700 do d:tick(.1);local n=#s.started;assert(n-prev<=4);prev=n end
    assert(d.state=="dancing" and #d.actors==50 and #s.released==50)
    d:stop();assert(d.state=="idle" and #s.removed==50 and next(s.active)==nil)
end)
test("50 including player preserves borrowed actor on cleanup",function()
    local h,s=makeHost({custom=true});s.active.player=true;local radius=1.133/(2*math.sin(math.pi/50))
    local d=Core.new(h,{count=50,radius=radius,forward=radius,borrowed="player"})
    assert(d:start(true));advance(d,700);assert(d.state=="dancing" and #d.actors==50 and #s.released==49)
    d:stop();assert(s.active.player==true and #s.removed==49)
end)
print("Passed "..passed.." tests")
