--!strict
-- Original procedural adaptation, inspired by Dick Crum's documented
-- Hora de la Campulung (6/8, four measures) and traditional hora handholds.
-- No sampled animation, music or game assets.
local M={}
local beats=8
-- {begin, end, foot (1=left,2=right), tangential root travel, radial landing}
-- Two slow steps; side-close-side; in/back; left-close-left.
local events={{0,1,2,.26,0},{1,2,1,.26,0},{2,2.66,2,.23,0},
    {2.66,3,1,.04,0},{3,4,2,.26,0},{4,5,1,0,.15},
    {5,6,2,0,-.12},{6,6.66,1,-.18,0},{6.66,7,2,-.03,0},{7,8,1,-.18,0}}
local total=0;for _,e in ipairs(events) do total+=e[4] end
local function smooth(t:number):number t=math.clamp(t,0,1);return t*t*(3-2*t) end
local function path(t:number):number
    local cycle=math.floor(t/beats);local localBeat=t-cycle*beats
    local sum=cycle*total
    for _,e in ipairs(events) do sum+=e[4]*smooth((localBeat-e[1])/(e[2]-e[1])) end
    return sum
end
function M.radius(count:number):number
    count=math.clamp(math.floor(count),4,12)
    return 1.133/(2*math.sin(math.pi/count))
end
function M.duration(style:number,bpm:number):number
    return (style==1 and 8 or 2)*60/math.clamp(bpm,90,170)
end
function M.angle(style:number,time:number,bpm:number,radius:number):number
    if style==1 then return path(time*math.clamp(bpm,90,170)/60)/radius end
    local period=M.duration(style,bpm)
    local speed=.5624*(bpm/115)/radius
    return time*speed+.012*math.sin(time/period*math.pi*4)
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
