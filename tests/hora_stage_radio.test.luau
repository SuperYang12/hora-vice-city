local M=require("../scripts/lib/hora_stage_radio")
local function harness(valid)
 local h={station=123,personal=true,playing=nil,mutes=0,restores=0,log=function()end}
 h.selected=function()return h.station,h.personal end
 h.tune=function(candidate,station) if valid[candidate] then h.playing={candidate,station};return true end;return false end
 h.confirm=function(candidate,station)return h.playing and h.playing[1]==candidate and h.playing[2]==station end
 h.off=function(candidate)if h.playing and h.playing[1]==candidate then h.playing=nil end end
 h.mute=function()h.mutes+=1;h.personal=false;return true end
 h.restore=function()h.restores+=1;h.personal=true end
 return M.new(h),h
end
local r,h=harness({radio=true});local targets={"speaker","radio"};r:tick(.25,targets);assert(r.state=="probe" and h.personal);r:tick(.25,targets);assert(h.personal);r:tick(.25,targets);assert(r.state=="active" and not h.personal and h.mutes==1);r:stop();assert(h.personal and h.restores==1 and h.playing==nil)
r,h=harness({});r:tick(.25,targets);assert(r.state=="failed" and h.personal and h.mutes==0)
r,h=harness({radio=true});h.personal=false;r:tick(.25,targets);assert(r.state=="idle" and h.playing==nil)
r,h=harness({radio=true});r:tick(.25,targets);h.playing=nil;for _=1,13 do r:tick(.25,targets) end;assert(r.state=="failed" and h.personal and h.mutes==0)
r,h=harness({radio=true});r:tick(.25,targets);r:tick(.25,targets);r:tick(.25,targets);h.playing=nil;for _=1,4 do r:tick(.25,targets) end;assert(h.personal and r.state=="failed")
r,h=harness({radio=true});r:tick(.25,targets);r:tick(.25,targets);r:tick(.25,targets);h.station=456;h.personal=true;r:tick(.25,targets);r:tick(.25,targets);r:tick(.25,targets);assert(r.station==456 and not h.personal);r:stop();assert(h.personal)
r,h=harness({radio=true});h.personal=false;r:tick(.25,targets,456);r:tick(.25,targets,456);r:tick(.25,targets,456);assert(r.state=="active" and r.station==456 and h.mutes==0);r:tick(.25,targets,0);assert(r.state=="idle" and not h.playing)
r,h=harness({radio=true});r:tick(.25,targets,456);r:tick(.25,targets,456);r:tick(.25,targets,456);assert(r.state=="active" and not h.personal and r.station==456);r:stop();assert(h.personal)
print("Stage radio: 8/8 state-machine tests passed")
