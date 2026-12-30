import math,random,unittest
from research.grip_geometry import ring,grip,elbow,norm,sub
class GeometryTests(unittest.TestCase):
    def test_ring_spacing(self):
        for angle in [0,.5,1.3,2.7]:
            points=ring(8,1.65,angle)
            self.assertAlmostEqual(norm(sub(points[0],points[1])),2*1.65*math.sin(math.pi/8))
            self.assertAlmostEqual(norm(sub(points[-1],points[0])),norm(sub(points[0],points[1])))
    def test_reach_overlap(self):
        rng=random.Random(44)
        for _ in range(1000):
            r1,r2=rng.uniform(.39,.75),rng.uniform(.39,.75)
            d=rng.uniform(.10,r1+r2-.081)
            a,b=(0,0,1.3),(d,0,1.3)
            p=grip(a,b,r1,r2)
            self.assertIsNotNone(p)
            self.assertLessEqual(norm(sub(p,a)),r1-.04+1e-8)
            self.assertLessEqual(norm(sub(p,b)),r2-.04+1e-8)
    def test_impossible(self): self.assertIsNone(grip((0,0,0),(2,0,0),.55,.55))
    def test_elbow_segments(self):
        a=(0,0,1.4);b=(.44,.0,1.15);e=elbow(a,b,.30,.29)
        self.assertAlmostEqual(norm(sub(e,a)),.30);self.assertAlmostEqual(norm(sub(e,b)),.29)
    def test_elbow_unreachable(self): self.assertIsNone(elbow((0,0,0),(1,0,0),.3,.3))
if __name__=='__main__':unittest.main()
