--!strict
-- Original circle choreographer. Engine interactions are injected for offline tests.
local M = {}
local TAU = 2 * math.pi
export type Point = { x: number, y: number, z: number, heading: number }
export type Host = {
    player: () -> (number?, number?, number?, number?),
    ground: (number, number, number) -> number?,
    queue: (number, Point) -> number?,
    poll: (number) -> (number, string?),
    release: (number) -> (),
    exists: (string) -> boolean,
    configure: (string, Point) -> boolean,
    remove: (string) -> (),
    customReady: () -> boolean,
    startCustom: (string) -> boolean,
    stopCustom: (string) -> (),
    startStock: (string) -> boolean,
    log: (string) -> (),
}
export type Config = { count: number?, radius: number?, forward: number?, borrowed: string? }
function M.formation(px: number, py: number, pz: number, heading: number, count: number, radius: number, forward: number): {Point}
    assert(count >= 4 and count <= 50 and count % 1 == 0)
    assert(radius >= .75 and radius <= 10)
    assert(forward >= radius and forward <= 12)
    local cx = px - math.sin(heading) * forward
    local cy = py + math.cos(heading) * forward
    local points: {Point} = {}
    -- First actor nearest player; the rest evenly spaced, all facing the circle.
    local initial = heading - math.pi / 2
    for i = 0, count - 1 do
        local angle = initial + TAU * i / count
        local x, y = cx + radius * math.cos(angle), cy + radius * math.sin(angle)
        local inward = math.atan2(x - cx, cy - y) % TAU
        table.insert(points, {x=x, y=y, z=pz, heading=inward})
    end
    return points
end
function M.new(host: Host, config: Config?): any
    local c: Config = config or {}
    local self: any = {
        host=host, count=c.count or 8, radius=c.radius or 2.25, forward=c.forward or 6.5, borrowed=c.borrowed,
        state="idle", points={}, actors={}, pending=nil, index=1,
        elapsed=0, wait=0, check=0, wantCustom=true, actualMode="none",
        abortReason="", origin=nil,
    }
    function self.clearActors(self: any)
        for _, h in ipairs(self.actors) do
            self.host.stopCustom(h)
            if h~=self.borrowed and self.host.exists(h) then self.host.remove(h) end
        end
        table.clear(self.actors)
    end
    function self.finish(self: any)
        self:clearActors()
        self.state="idle"; self.points={}; self.pending=nil; self.actualMode="none"
        self.host.log("Hora stopped: "..self.abortReason)
    end
    function self.stop(self: any, reason: string?)
        self.abortReason=reason or "manual"
        self:clearActors()
        if self.pending then
            -- Do not lose ownership of a still-loading spawn: drain it and remove
            -- only the precise actor returned by the tracked request.
            self.state="draining"; self.elapsed=0
        else
            self:finish()
        end
    end
    function self.start(self: any, custom: boolean?): boolean
        if self.state ~= "idle" then return false end
        local px,py,pz,hd = self.host.player()
        if px==nil or py==nil or pz==nil or hd==nil then
            self.host.log("Stand on foot on a flat, empty part of the beach.")
            return false
        end
        self.points=M.formation(px,py,pz,hd,self.count,self.radius,self.forward)
        self.origin={x=px,y=py,z=pz}
        self.index=1; self.wait=0; self.elapsed=0; self.wantCustom=custom~=false
        self.state="planning"
        self.host.log("Checking the dance circle.")
        return true
    end
    function self.beginDance(self: any)
        local useCustom=self.wantCustom and self.host.customReady()
        local ok=true
        if useCustom then
            for _, h in ipairs(self.actors) do
                if not self.host.startCustom(h) then ok=false; break end
            end
        end
        if not useCustom or not ok then
            if self.borrowed then self:stop("player dance setup refused");return end
            for _, h in ipairs(self.actors) do self.host.stopCustom(h) end
            for _, h in ipairs(self.actors) do
                if not self.host.startStock(h) then self:stop("dance task refused"); return end
            end
            self.actualMode="stock"
        else
            self.actualMode="hora"
        end
        self.state="dancing"; self.check=0
        self.host.log("Hora: "..tostring(#self.actors).." dancers started together ("..self.actualMode..").")
    end
    function self.tick(self: any, dt: number)
        if dt ~= dt or dt < 0 or dt == math.huge then dt=0 end
        dt=math.min(dt,0.5)
        if self.state=="idle" then return end
        if self.state=="draining" then
            self.elapsed+=dt
            local req=self.pending
            if req then
                local state,h=self.host.poll(req)
                if state==2 or state==3 or state==0 or self.elapsed>12 then
                    if state==2 and h and h~=self.borrowed and self.host.exists(h) then self.host.remove(h) end
                    self.host.release(req); self.pending=nil; self:finish()
                end
            else self:finish() end
            return
        end
        if self.state=="planning" then
            local p=self.points[self.index]
            local z=self.host.ground(p.x,p.y,p.z)
            if not z or math.abs(z-(self.origin.z))>1.20 then
                self:stop("ground unsuitable; move to an open, flat spot")
                return
            end
            p.z=z
            self.index+=1
            if self.index>#self.points then self.index=1; self.state="spawning" end
            return
        end
        if self.state=="spawning" then
            if self.pending then
                self.elapsed+=dt
                local state,h=self.host.poll(self.pending)
                if state==1 and self.elapsed<=10 then return end
                if state==1 then self:stop("spawn timeout"); return end
                self.host.release(self.pending); self.pending=nil
                if state~=2 or not h or h==self.borrowed or not self.host.exists(h) then self:stop("spawn refused"); return end
                table.insert(self.actors,h)
                if not self.host.configure(h,self.points[self.index]) then self:stop("actor setup refused"); return end
                self.index+=1;self.wait=0.15;self.elapsed=0
                if self.index>#self.points then self.state="ready"; self.elapsed=0 end
                return
            end
            self.wait-=dt
            if self.wait>0 then return end
            if self.borrowed and self.index==1 then
                if not self.host.exists(self.borrowed) then self:stop("borrowed player unavailable");return end
                table.insert(self.actors,self.borrowed)
                if not self.host.configure(self.borrowed,self.points[1]) then self:stop("borrowed player refused");return end
                self.index=2;self.wait=.15;return
            end
            self.pending=self.host.queue(self.index,self.points[self.index])
            self.elapsed=0
            if not self.pending or self.pending==0 then self.pending=nil;self:stop("spawn queue refused") end
            return
        end
        if self.state=="ready" then
            -- Allow one tick for all actors to settle, and a short window for our
            -- original clip to stream. Stock fallback remains available.
            self.elapsed+=dt
            if self.elapsed>=0.25 and (not self.wantCustom or self.host.customReady() or self.elapsed>=3) then
                if self.count>12 then
                    if not self.wantCustom or not self.host.customReady() then self:stop("crowd rig unavailable");return end
                    self.activation=1;self.state="activating"
                else self:beginDance() end
            end
            return
        end
        if self.state=="activating" then
            for _=1,4 do
                local h=self.actors[self.activation]
                if not h then self.actualMode="hora";self.state="dancing";self.check=0;self.host.log("Hora: "..tostring(#self.actors).." dancers started together (hora).");return end
                if not self.host.startCustom(h) then self:stop("crowd actor setup refused");return end
                self.activation+=1
            end
            return
        end
        if self.state=="dancing" then
            self.check+=dt
            if self.check<0.7 then return end
            self.check=0
            local px,py,pz=self.host.player()
            if px==nil or py==nil or pz==nil then self:stop("player unavailable"); return end
            local dx,dy,dz=px-self.origin.x,py-self.origin.y,pz-self.origin.z
            if dx*dx+dy*dy+dz*dz>35*35 then self:stop("left the scene"); return end
            for _,h in ipairs(self.actors) do
                if not self.host.exists(h) then self:stop("actor unloaded"); return end
            end
        end
    end
    function self.unload(self: any)
        self:clearActors()
        if self.pending then
            local req=self.pending
            local state,h=self.host.poll(req)
            if state==2 and h and h~=self.borrowed and self.host.exists(h) then self.host.remove(h) end
            self.host.release(req); self.pending=nil
        end
        self.state="idle"
    end
    return self
end
return M
