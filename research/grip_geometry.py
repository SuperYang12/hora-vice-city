"""Original hand-contact geometry reference; independent of game API."""
from math import sqrt, sin, cos, pi

def add(a,b): return tuple(x+y for x,y in zip(a,b))
def sub(a,b): return tuple(x-y for x,y in zip(a,b))
def mul(a,k): return tuple(x*k for x in a)
def dot(a,b): return sum(x*y for x,y in zip(a,b))
def norm(a): return sqrt(dot(a,a))
def unit(a):
    n=norm(a)
    if n<1e-10: raise ValueError("zero vector")
    return mul(a,1/n)
def ring(n,r,angle=0):
    if n<3 or r<=0: raise ValueError("invalid ring")
    return [(r*cos(angle+2*pi*i/n),r*sin(angle+2*pi*i/n),0) for i in range(n)]
def grip(a,b,reach_a,reach_b,margin=.04):
    """One shared target (or None if incompatible): lies within both reach limits."""
    ra,rb=reach_a-margin,reach_b-margin
    d=norm(sub(b,a))
    if min(ra,rb)<=0 or d>ra+rb or d<1e-9: return None
    low,high=max(0,d-rb),min(d,ra)
    return add(a,mul(unit(sub(b,a)),(low+high)*.5))
def elbow(shoulder,wrist,upper,lower,pole=(0,0,-1)):
    """Analytic two-link solution; returns elbow or None for unreachable targets."""
    delta=sub(wrist,shoulder);d=norm(delta)
    if min(upper,lower)<=0 or d<1e-8 or d>upper+lower or d<abs(upper-lower): return None
    v=unit(delta);p=sub(pole,mul(v,dot(pole,v)))
    if norm(p)<1e-8:p=sub((1,0,0),mul(v,v[0]))
    if norm(p)<1e-8:p=sub((0,1,0),mul(v,v[1]))
    x=(upper**2-lower**2+d**2)/(2*d);y=sqrt(max(0,upper**2-x*x))
    return add(add(shoulder,mul(v,x)),mul(unit(p),y))
