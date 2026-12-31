--!strict
-- Original procedural adaptation, inspired by Dick Crum's documented
-- Hora de la Campulung (6/8, four measures) and traditional hora handholds.
-- No sampled animation, music or game assets.
local M={}
local beats=20
-- Extended social-dance phrase: two right/close sequences, two inward/back
-- accents, two left/close returns. Preserve fast steps, extend directional
-- travel so the group has time to complete each figure before reversing.
-- {begin, end, foot (1=left,2=right), tangential root travel, radial landing}
local events={{0,1,2,.26,0},{1,2,1,.26,0},{2,2.66,2,.23,0},
    {2.66,3,1,.04,0},{3,4,2,.26,0},
    {4,5,1,.26,0},{5,6,2,.26,0},{6,6.66,1,.23,0},
    {6.66,7,2,.04,0},{7,8,1,.26,0},
    {8,9,2,0,.15},{9,10,1,0,-.12},{10,11,2,0,.15},{11,12,1,0,-.12},
    {12,13,2,-.25,0},{13,14,1,-.25,0},{14,14.66,2,-.22,0},
    {14.66,15,1,-.04,0},{15,16,2,-.25,0},
    {16,17,1,-.25,0},{17,18,2,-.25,0},{18,18.66,1,-.22,0},
    {18.66,19,2,-.04,0},{19,20,1,-.25,0}}
local total=0;local starts={};local speeds={};local slopes={}
for i,e in ipairs(events) do starts[i]=total;total+=e[4];speeds[i]=e[4]/(e[2]-e[1]) end
-- Continuous, shape-preserving speeds between adjacent movements. At a real
-- direction change or stationary accent the velocity reaches zero; otherwise
-- it flows uninterrupted through the next footfall.
local function join(a:number,b:number):number
    if a*b<=0 then return 0 end
    return 2*a*b/(a+b)
end
for i=1,#events do slopes[i]=join(speeds[(i-2)%#events+1],speeds[i]) end
local function smooth(t:number):number t=math.clamp(t,0,1);return t*t*(3-2*t) end
local function path(t:number):number
    local cycle=math.floor(t/beats);local localBeat=t-cycle*beats
    local i=1;while i<#events and localBeat>=events[i][2] do i+=1 end
    local e=events[i];local span=e[2]-e[1];local u=math.clamp((localBeat-e[1])/span,0,1)
    local u2,u3=u*u,u*u*u
    local a,b=starts[i],starts[i]+e[4]
    local m0,m1=slopes[i]*span,slopes[i%#events+1]*span
    return cycle*total+(2*u3-3*u2+1)*a+(u3-2*u2+u)*m0+(-2*u3+3*u2)*b+(u3-u2)*m1
end
function M.radius(count:number):number
    count=math.clamp(math.floor(count),4,50)
    return 1.133/(2*math.sin(math.pi/count))
end
function M.duration(style:number,bpm:number):number
    return (style==1 and beats or 2)*60/math.clamp(bpm,90,170)
end
function M.angle(style:number,time:number,bpm:number,radius:number):number
    if style==1 then return path(time*math.clamp(bpm,90,170)/60)/radius end
    local period=M.duration(style,bpm)
    local speed=.5624*(bpm/115)/radius
    local accent=math.min(.012,speed*period/(4*math.pi)*.45)
    return time*speed+accent*math.sin(time/period*math.pi*4)
end
function M.foot(style:number,phase:number,leg:number,bpm:number,radius:number):(number,number,number)
    if style~=1 then
        local p=(phase+(leg-1)*.5)%1;local stance=.55
        local travel=math.clamp(.5624*(bpm/115)*M.duration(style,bpm)*stance*.5,.10,.17)
        if p<stance then return travel*(1-2*p/stance),0,0 end
        local f=(p-stance)/(1-stance);local pulse=math.sin(math.pi*f)
        return travel*(2*smooth(f)-1),.12*pulse^1.5,.025*pulse
    end
    local t=(phase%1)*beats
    local lastEnd=-math.huge;local lastRadial=0
    local current:any=nil
    for _,shift in ipairs({-beats,0}) do
        for _,e in ipairs(events) do
            if e[3]==leg then
                local start,finish=e[1]+shift,e[2]+shift
                if finish<=t and finish>lastEnd then lastEnd=finish;lastRadial=e[5] end
                if t>=start and t<finish then current={start=start,finish=finish,radial=e[5]} end
            end
        end
    end
    local world=path(lastEnd);local radial=lastRadial;local lift=0
    if current then
        local f=(t-current.start)/(current.finish-current.start);local easing=smooth(f)
        world=world+(path(current.finish)-world)*easing
        radial=lastRadial+(current.radial-lastRadial)*easing
        local amplitude=(current.finish-current.start)<.5 and .075 or .12
        lift=amplitude*math.sin(math.pi*f)^1.5
    end
    return math.clamp(world-path(t),-.19,.19),lift,radial
end
return M
