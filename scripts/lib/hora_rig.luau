--!strict
-- Rig-space math, deterministic and independent of game APIs.
local M={}
function M.v(x:number,y:number,z:number): any return {x=x,y=y,z=z} end
function M.add(a:any,b:any):any return M.v(a.x+b.x,a.y+b.y,a.z+b.z) end
function M.sub(a:any,b:any):any return M.v(a.x-b.x,a.y-b.y,a.z-b.z) end
function M.mul(a:any,s:number):any return M.v(a.x*s,a.y*s,a.z*s) end
function M.dot(a:any,b:any):number return a.x*b.x+a.y*b.y+a.z*b.z end
function M.cross(a:any,b:any):any return M.v(a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x) end
function M.norm(a:any):number return math.sqrt(M.dot(a,a)) end
function M.unit(a:any):any local n=M.norm(a);if n<1e-8 then return nil end;return M.mul(a,1/n) end
function M.dist(a:any,b:any):number return M.norm(M.sub(a,b)) end
function M.q(x:number,y:number,z:number,w:number):any return {x=x,y=y,z=z,w=w} end
function M.qnorm(q:any):any local l=math.sqrt(q.x*q.x+q.y*q.y+q.z*q.z+q.w*q.w);if l<1e-8 then return M.q(0,0,0,1) end;return M.q(q.x/l,q.y/l,q.z/l,q.w/l) end
function M.qmul(a:any,b:any):any return M.qnorm(M.q(a.w*b.x+a.x*b.w+a.y*b.z-a.z*b.y,a.w*b.y-a.x*b.z+a.y*b.w+a.z*b.x,a.w*b.z+a.x*b.y-a.y*b.x+a.z*b.w,a.w*b.w-a.x*b.x-a.y*b.y-a.z*b.z)) end
function M.qinv(q:any):any return M.q(-q.x,-q.y,-q.z,q.w) end
function M.localq(parent:any,child:any):any return M.qmul(M.qinv(parent),child) end
function M.basis(x:any,y:any,z:any):any
    x=M.unit(x);if not x then return nil end
    y=M.unit(M.sub(y,M.mul(x,M.dot(y,x))));if not y then return nil end
    local cross=M.cross(x,y);local zz=M.unit(z);if not zz or M.dot(cross,zz)<0.7 then return nil end;z=cross
    local m00,m01,m02=x.x,y.x,z.x;local m10,m11,m12=x.y,y.y,z.y;local m20,m21,m22=x.z,y.z,z.z
    local tr=m00+m11+m22;local q
    if tr>0 then local s=math.sqrt(tr+1)*2;q=M.q((m21-m12)/s,(m02-m20)/s,(m10-m01)/s,s/4)
    elseif m00>m11 and m00>m22 then local s=math.sqrt(1+m00-m11-m22)*2;q=M.q(s/4,(m01+m10)/s,(m02+m20)/s,(m21-m12)/s)
    elseif m11>m22 then local s=math.sqrt(1+m11-m00-m22)*2;q=M.q((m01+m10)/s,s/4,(m12+m21)/s,(m02-m20)/s)
    else local s=math.sqrt(1+m22-m00-m11)*2;q=M.q((m02+m20)/s,(m12+m21)/s,s/4,(m10-m01)/s) end
    return M.qnorm(q)
end
function M.arc(a:any,b:any):any
    a=M.unit(a);b=M.unit(b);if not a or not b then return M.q(0,0,0,1) end
    local d=math.clamp(M.dot(a,b),-1,1)
    if d>0.99999 then return M.q(0,0,0,1) end
    if d< -0.99999 then local axis=M.unit(M.cross(a,M.v(0,0,1))) or M.unit(M.cross(a,M.v(0,1,0)));return M.q(axis.x,axis.y,axis.z,0) end
    local c=M.cross(a,b);return M.qnorm(M.q(c.x,c.y,c.z,1+d))
end
function M.shared(a:any,b:any,r1:number,r2:number):any
    local d=M.dist(a,b);if d<0.02 or d>r1+r2-0.04 then return nil end
    local lo=math.max(0,d-r2+0.02);local hi=math.min(d,r1-0.02);if lo>hi then return nil end
    local p=M.add(a,M.mul(M.sub(b,a),(lo+hi)*0.5/d))
    for _,lower in ipairs({0.23,0.16,0.08,0}) do local t=M.add(p,M.v(0,0,-lower));if M.dist(a,t)<=r1 and M.dist(b,t)<=r2 then return t end end
    return nil
end
function M.twoBone(a:any,b:any,l1:number,l2:number,pole:any):any
    local ab=M.sub(b,a);local d=M.norm(ab);if l1<0.05 or l2<0.05 or d<0.001 then return nil end
    local dir=M.mul(ab,1/d);local cd=math.clamp(d,math.abs(l1-l2)+0.002,l1+l2-0.002)
    local endp=M.add(a,M.mul(dir,cd));local p=M.unit(M.sub(pole,M.mul(dir,M.dot(pole,dir))))
    if not p then p=M.unit(M.cross(dir,M.v(0,1,0))) or M.unit(M.cross(dir,M.v(1,0,0))) end
    if not p then return nil end
    local along=(l1*l1-l2*l2+cd*cd)/(2*cd);local height=math.sqrt(math.max(0,l1*l1-along*along))
    return M.add(M.add(a,M.mul(dir,along)),M.mul(p,height)),endp
end
function M.qblend(a:any,b:any,t:number):any
    t=math.clamp(t,0,1)
    local sign=a.x*b.x+a.y*b.y+a.z*b.z+a.w*b.w<0 and -1 or 1
    return M.qnorm(M.q(a.x*(1-t)+b.x*t*sign,a.y*(1-t)+b.y*t*sign,a.z*(1-t)+b.z*t*sign,a.w*(1-t)+b.w*t*sign))
end
function M.limb(chain:any,target:any,pole:any,keepEnd:boolean?):any
    local a,b,c=chain.first,chain.mid,chain.last
    local elbow,wrist=M.twoBone(a.p,target,M.dist(a.p,b.p),M.dist(b.p,c.p),pole)
    if not elbow then return nil end
    local qA=M.qmul(M.arc(M.sub(b.p,a.p),M.sub(elbow,a.p)),a.q)
    local deltaB=M.arc(M.sub(c.p,b.p),M.sub(wrist,elbow))
    local qB=M.qmul(deltaB,b.q);local qC=keepEnd and c.q or M.qmul(deltaB,c.q)
    return {first=M.localq(chain.parent.q,qA),mid=M.localq(qA,qB),last=M.localq(qB,qC),endpoint=wrist}
end
return M
