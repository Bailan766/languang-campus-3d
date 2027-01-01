"""One deterministic, ground-rooted broadleaf for the campus MultiMeshes."""

import math
import random

from mathutils import Vector


UP = Vector((0, 0, 1))
GOLDEN_ANGLE = 2.39996323


def radial(angle):
    return Vector((math.cos(angle), math.sin(angle), 0))


class Surface:
    def __init__(self):
        self.points = []
        self.faces = []
        self.uvs = []  # Per corner, so a bark seam doesn't break smooth normals.
        self.slots = []
        self.colors = []

    def tube(self, path, radii, sides, trunk=False):
        """Transport rings down a curved stem. Children start inside a parent ring."""
        axis = Vector((1, 0, 0)) if trunk else UP
        v = 0.0
        for i, (center, radius) in enumerate(zip(path, radii)):
            tangent = (path[min(i + 1, len(path) - 1)] - path[max(0, i - 1)]).normalized()
            if trunk and i <= 5:
                tangent = UP  # Level paint boundary even on a leaning stem.
            axis = (axis - tangent * axis.dot(tangent)).normalized()
            across = tangent.cross(axis)
            ring = len(self.points)
            prev_v = v
            if i:
                v += (center - path[i - 1]).length * 6
            if not radius:
                # Close the shoot with a single bud instead of a hollow ring.
                self.points.append(center)
                for j in range(sides):
                    self.faces.append((ring - sides + j, ring - sides + (j + 1) % sides, ring))
                    self.slots.append(0)
                    self.uvs.extend(((j/sides, prev_v), ((j+1)/sides, prev_v), ((j+.5)/sides, v)))
                return
            for j in range(sides):
                a = math.tau * j / sides
                r = radius
                if trunk:
                    # Buttresses merge continuously into the bole, not separate spikes.
                    flare = max(0.0, 1.0 - max(0.0, center.z) / .073)
                    r *= 1 + .04 * math.sin(3*a + 5*center.z) + flare * (.17*math.cos(5*a) + .08*math.sin(2*a))
                self.points.append(center + r * (axis * math.cos(a) + across * math.sin(a)))
            if not i:
                continue
            slot = 0
            if trunk and i <= 5:
                slot = 1 if i <= 4 else 2  # limewash, then a narrow red rim
            for j in range(sides):
                a, b = ring + j, ring + (j + 1) % sides
                self.faces.append((a - sides, b - sides, b, a))
                self.slots.append(slot)
                u, end = j / sides, (j + 1) / sides
                self.uvs.extend(((u, prev_v), (end, prev_v), (end, v), (u, v)))


def spray(leaves, rng, base, heading, size, bloom=False):
    """A small curved spray, pivoted at the painted stems (256,492) of a 512 tile."""
    axis = heading.normalized()
    side = axis.cross(UP).normalized()
    roll = rng.uniform(-1.25, 1.25)
    side = side * math.cos(roll) + axis.cross(side) * math.sin(roll)
    half = size * rng.uniform(.36, .51)
    tip = base + axis * size - UP * rng.uniform(.006, .024)
    start = len(leaves.points)
    leaves.points.extend((base - side*half, base + side*half,
                          tip + side*half + UP*.009, tip - side*half - UP*.009))
    leaves.faces.append((start, start+1, start+2, start+3))
    leaves.slots.append(0)
    # Only the two green sprigs and the ivory raceme share this attachment point.
    u = 0.0 if bloom or rng.random() < .55 else .5
    v = 0.0 if bloom else .5
    leaves.uvs.extend(((u+.004, v+.019), (u+.496, v+.019), (u+.496, v+.496), (u+.004, v+.496)))
    light = min(1.0, .58 + .42*base.z + rng.uniform(-.08, .13))
    warm = rng.uniform(.86, 1.0)
    for k in (.80, .80, 1.0, 1.0):
        leaves.colors.append((light*warm*k, light*k, light*.90*k, 1.0))


def feather(twigs, leaves, rng, start, end, angle, start_radius):
    """Alternate short side shoots along each terminal branch, then fan its tip."""
    for i, sign in enumerate((-1, 1, 0)):
        azimuth = angle + sign*rng.uniform(.76, 1.45)
        direction = radial(azimuth)
        if sign:
            t = .26 + .4*i
            joint = start.lerp(end, t)
            bud = joint + direction*rng.uniform(.041, .076) + UP*rng.uniform(-.025, .068)
            twigs.tube([joint, bud], [min(.0015, start_radius * (1-t) * .80), 0], 3)
        else:
            joint, bud = start, end
        # Anchor on the actual wood, not the surface of a hypothetical crown.
        for j, t in enumerate((.34, .70, 1.0, 1.0)):
            yaw = azimuth + (-1 if j % 2 else 1) * rng.uniform(.25, 1.36)
            pitch = rng.uniform(-.62, .72) if j < 2 else rng.uniform(.05, 1.33)
            bloom = j == 2 and rng.random() < .25
            spray(leaves, rng, joint.lerp(bud, t), radial(yaw) + UP*pitch,
                  rng.uniform(.070, .114), bloom)


def build_geometry():
    rng = random.Random(70419)
    wood, leaves, twigs = Surface(), Surface(), Surface()
    # A continuous, slightly wandering leader keeps the forks at different levels.
    levels = [-.016, .009, .031, .071, .128, .133, .224,
              .299, .348, .383, .446, .481, .537, .586, .634, .701, .749, .814, .935]
    radii = [.044, .036, .027, .022, .021, .021, .020,
             .019, .017, .015, .014, .012, .011, .009, .008, .006, .005, .0035, 0]
    leader = []
    for h in levels:
        lean = Vector((.054*h, -.022*h, h))
        leader.append(lean + radial(h*14) * (.018*max(0, h)))
    wood.tube(leader, radii, 14, trunk=True)

    # Low limbs reach sideways; the upper ones become shorter and more upright.
    for n, origin in enumerate(leader[7:-1]):
        angle = n*GOLDEN_ANGLE + rng.uniform(-.27, .27)
        forward, side = radial(angle), radial(angle + math.pi/2)
        reach = (.306 - .21*(n/10)**2) * rng.uniform(.88, 1.13)
        rise = rng.uniform(.17, .25) * (1 - .53*(n/10)**3)
        bow = rng.uniform(-.055, .055)
        path = [origin]
        for t in (.29, .55, .78, 1.0):
            point = origin + forward*(reach*t) + side*(bow*t*t + rng.uniform(-.013, .013))
            path.append(point + UP*(rise*(1.42*t - .42*t*t) + rng.uniform(-.013, .013)))
        r = .011 - .0075*(n/10)
        taper = [r, r*.82, r*.57, r*.32, 0]
        wood.tube(path, taper, 6 if n < 6 else 5)
        feather(twigs, leaves, rng, path[-2], path[-1], angle, taper[-2])
        for j in range(1, 5):
            yaw = angle + (-1 if j % 2 else 1)*rng.uniform(.52, 1.26)
            t = rng.uniform(.58, .99) if j < 4 else rng.uniform(.21, .49)
            start = path[j-1].lerp(path[j], t)
            length = rng.uniform(.094, .155) * (1 - .27*(n/10)**2)
            end = start + radial(yaw)*length + UP*rng.uniform(-.023, .112)
            mid = start.lerp(end, .52) + UP*rng.uniform(.002, .031) + side*rng.uniform(-.018, .018)
            radius = min(.0048, .76 * (taper[j-1]*(1-t) + taper[j]*t))
            twigs.tube([start, mid, end], [radius, radius*.68, 0], 4)
            feather(twigs, leaves, rng, mid, end, yaw, radius*.68)
    feather(twigs, leaves, rng, leader[-2], leader[-1], 1.3, radii[-2])

    # Preserve the trunk origin and branch junctions under per-instance scaling.
    parts = wood, leaves, twigs
    points = [p for part in parts for p in part.points]
    width = max(max(p[k] for p in points) - min(p[k] for p in points) for k in (0, 1))
    height = max(p.z for p in points)
    for p in points:
        p.x /= width
        p.y /= width
        p.z /= height
    return parts
