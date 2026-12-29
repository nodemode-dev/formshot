# Ocean jasper, 12 cm across: crowded round orbs in green, cream, rose and mustard, each with rings and a ray-marked middle

rings_ = 4         # rings in an orb (2 to 7)
@pixel(units=7, out="z id edge ray")
def orb(x, y):
    f1, f2, who, ry = 9, 9, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 14) % 7, (j + 14) % 7
            me = 1 + u + 7 * v
            px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 2203) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 2204) - 0.5)
            r0 = 0.45 + 0.75 * rnd(u, v, 2201)
            z = (hypot(px, py) + 0.03 * fbm(x, y, 0.25, 0.25, 2202, 3)) / r0
            if z < f1:
                f2, f1, who = f1, z, me
                ry = atan2(py, px)
            elif z < f2:
                f2 = z
    return f1, who, f2 - f1, ry
o = orb()
own, two = tile_random(o.id, seed=2207).value, tile_random(o.id, seed=2208).value
d = fine_detail(size=0.02, specks=0.4, pits=0.05, seed=2209)
t = o.z * rings_ * 1.5 + own
ring = 0.5 + 0.5 * sin(6.2832 * t)
ray = 0.5 + 0.5 * sin(o.ray * 44 + 6 * fbm(freq=16, octaves=3, seed=2210))
hue = ramp(own, [(0, "#4f7a5c"), (0.2, "#8fae7c"), (0.4, "#e2d3ae"), (0.55, "#cf8f86"), (0.7, "#c79a3f"), (0.85, "#3f5c56")], interpolation="constant")
alt = ramp(two, [(0, "#efe5cc"), (0.4, "#d9b5a4"), (0.65, "#a9c1a0"), (0.85, "#7c3b34")], interpolation="constant")
body = mix(hue, alt, ring.smoothstep(0.35, 0.65)) * (0.86 + 0.22 * ray)
gap = (0.04 + 0.12 * (o.z > 0.62) - o.edge).smoothstep(0, 0.05)
fill = mix("#7d8f78", "#d8d2bd", fbm(freq=18, octaves=5, seed=2211))
stone = mix(body, fill, gap * 0.85) * (0.72 + 0.56 * d.tone)
material(relief=0.0004, tile_size=0.12, base=surface(albedo=stone, roughness=0.1 + 0.08 * d.tone, height=0.5 + 0.06 * d.height))
