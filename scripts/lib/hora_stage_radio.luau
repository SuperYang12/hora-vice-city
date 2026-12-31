--!strict
-- Transfer the player's selected in-game station to ONE owned world emitter.
-- No external media access, decode, download, recording or audio generation.
local M={}
function M.new(host:any):any
    local self:any={host=host,state="idle",station=nil,emitter=nil,muted=false,index=1,wait=0,tries=0,targets={},acc=0}
    function self.restore(self:any)
        if self.muted then self.host.restore();self.muted=false end
    end
    function self.stop(self:any)
        if self.emitter then self.host.off(self.emitter) end
        self:restore();self.state="idle";self.station=nil;self.emitter=nil;self.targets={};self.acc=0
    end
    function self.nextCandidate(self:any)
        if self.emitter then self.host.off(self.emitter);self.emitter=nil end
        while self.index<=#self.targets do
            local candidate=self.targets[self.index];self.index+=1
            if self.host.tune(candidate,self.station) then
                self.emitter=candidate;self.state="probe";self.wait=0;self.tries=0;return
            end
        end
        self:restore();self.state="failed";self.host.log("No compatible stage radio emitter; headphone playback unchanged.")
    end
    function self.begin(self:any,station:number,targets:{string})
        if self.emitter then self.host.off(self.emitter) end
        self.emitter=nil;self.station=station;self.targets=targets;self.index=1;self.wait=0;self.tries=0
        self:nextCandidate()
    end
    function self.tick(self:any,dt:number,targets:{string},desired:number?)
        self.acc+=dt;if self.acc<.25 then return end
        local step=self.acc;self.acc=0
        local selected,on=self.host.selected()
        if desired~=self.lastDesired then
            self:stop();self.lastDesired=desired
        end
        if desired==0 then return end
        local manual=desired~=nil
        if manual and (self.state=="idle" or self.station~=desired) then
            self:begin(desired,targets);return
        end
        if not manual and on and selected and selected~=self.station then
            -- User deliberately chose another station. Don't fight the wheel.
            self:begin(selected,targets);return
        end
        if not manual and self.state=="idle" and on and selected then self:begin(selected,targets);return end
        if self.state=="probe" then
            self.wait+=step
            if self.host.confirm(self.emitter,self.station) then self.tries+=1 else self.tries=0 end
            if self.tries>=2 then
                -- Personal audio can only be disabled after the world entity
                -- reports both its tuned station and its active radio state.
                if on and (manual or selected==self.station) then self.muted=self.host.mute() or self.muted end
                self.state="active";self.wait=0;self.tries=0;self.host.log("Stage radio emitter confirmed; listening through world audio.")
            elseif self.wait>=3 then self:nextCandidate() end
        elseif self.state=="active" then
            if not self.host.confirm(self.emitter,self.station) then
                self.tries+=1;if self.tries>=4 then self:nextCandidate() end
            else
                self.tries=0
                if on and (manual or selected==self.station) then self.muted=self.host.mute() or self.muted end
            end
        elseif self.state=="failed" then
            if not manual and not on then self.station=nil;self.state="idle" end
        end
    end
    return self
end
return M
