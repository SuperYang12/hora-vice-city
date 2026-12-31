local C=require("../scripts/lib/hora_choreo")
local Core=require("../scripts/lib/hora_core")
local passed=0
local function test(name,fn) local ok,e=pcall(fn);if not ok then error(name..": "..tostring(e)) end;passed+=1;print("PASS "..name) end
local function near(a,b,t) assert(math.abs(a-b)<t,tostring(a).." != "..tostring(b)) end
test("4 to 50 dancers preserve constant adjacent chord",function()
    for n=4,50 do
        local radius=C.radius(n);assert(radius>=.75 and radius<10)
        local pts=Core.formation(3,5,1,0,n,radius,math.max(6.5,radius+2.5));assert(#pts==n)
        for i,p in ipairs(pts) do local q=pts[i%n+1];near(math.sqrt((p.x-q.x)^2+(p.y-q.y)^2),1.133,1e-5) end
    end
end)
test("Long Moldovan phrase advances, holds, and reverses",function()
    local radius=C.radius(8);local sec=60/145
    near(C.duration(1,145),20*sec,1e-5)
    assert(C.angle(1,8*sec,145,radius)>C.angle(1,4*sec,145,radius))
    near(C.angle(1,8*sec,145,radius),C.angle(1,12*sec,145,radius),1e-5)
    local right=C.angle(1,8*sec,145,radius)
    local left=C.angle(1,12*sec,145,radius)-C.angle(1,20*sec,145,radius)
    assert(C.angle(1,20*sec,145,radius)<C.angle(1,16*sec,145,radius))
    assert(left/right>.90 and left/right<=1.0)
    assert(C.angle(1,20*sec,145,radius)>0)
    near(C.angle(1,40*sec,145,radius),2*C.angle(1,20*sec,145,radius),1e-5)
end)
test("Same-direction footfall transitions preserve velocity",function()
    local sec=60/145;local r=C.radius(8);local eps=.0001
    local a=C.angle(1,sec-eps,145,r);local b=C.angle(1,sec,145,r);local c=C.angle(1,sec+eps,145,r)
    assert(b>a and c>b);near((b-a)/eps,(c-b)/eps,.01)
end)
test("Moldovan foot accents are inward and outward",function()
    local _,_,a=C.foot(1,8.99/20,2,145,C.radius(8));assert(a>.13)
    local _,_,b=C.foot(1,9.99/20,1,145,C.radius(8));assert(b<-.10)
end)
test("all pose samples finite, bounded and periodic",function()
    for style=1,2 do for _,bpm in ipairs({90,115,145,170}) do for leg=1,2 do
        local r=C.radius(8)
        for k=0,1000 do
            local x,z,y=C.foot(style,k/1000,leg,bpm,r)
            assert(x==x and y==y and z==z and math.abs(x)<=.191 and z>=-1e-8 and z<=.121 and math.abs(y)<=.151)
        end
        local x,z,y=C.foot(style,0,leg,bpm,r);local xx,zz,yy=C.foot(style,1,leg,bpm,r)
        near(x,xx,1e-6);near(z,zz,1e-6);near(y,yy,1e-6)
        local ax,az,ay=C.foot(style,1-1e-6,leg,bpm,r)
        near(x,ax,.001);near(z,az,.001);near(y,ay,.001)
    end end end
end)
test("party trajectory monotonic across supported tempos",function()
    for _,bpm in ipairs({90,115,170}) do
        for n=4,50 do local r=C.radius(n);local last=0
            for i=1,1000 do local a=C.angle(2,i/100,bpm,r);assert(a>last);last=a end
        end
    end
end)
print("Passed "..passed.." choreography tests")
