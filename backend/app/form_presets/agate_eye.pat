# Eye agate, 8 cm across: perfect round eyes, ring in ring, white and tan on warm brown stone, some touching and sharing their outer rings

rings_ = 5         # rings in an eye (3 to 8)
@pixel(units=4, out="z id")
def eyes(x, y):
    best, who = 9, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 8) % 4, (j + 8) % 4
            if rnd(u, v, 2105) < 0.9:
                me = 1 + u + 4 * v
                px, py = x - i - 0.5 - 0.8 * (rnd(u, v, 2102) - 0.5), y - j - 0.5 - 0.8 * (rnd(u, v, 2103) - 0.5)
                r0 = 0.16 + 0.34 * rnd(u, v, 2101)
                z = hypot(px, py) - r0
                if z < best:
                    best, who = z, me
    return best, who
e = eyes()
d = fine_detail(size=0.015, specks=0.2, pits=0.03, seed=2106)
own = tile_random(e.id, seed=2107).value
t = e.z * rings_ * 2.6 + own
line = (0.5 + 0.5 * sin(6.2832 * t)).smoothstep(0.25, 0.75)
thin = 0.5 + 0.5 * sin(6.2832 * t * 3)
flow = warp(fbm(freq=3, octaves=6, gain=0.5, seed=2108), amount=0.05, freq=4, seed=2109)
near = (0.24 - e.z).smoothstep(0, 0.1)
bed = ramp(flow + 0.06 * sin(flow * 160), [(0.25, "#7a4526"), (0.5, "#a8693a"), (0.75, "#cf9a62")])
rings2 = mix(mix("#8d4a28", "#c48a54", own), "#f0e6d2", line) * (0.88 + 0.2 * thin)
pupil = (-0.10 - e.z - 0.1 * own).smoothstep(0, 0.02)
stone = mix(mix(bed, rings2, near), "#4a2618", 0.8 * pupil) * (0.78 + 0.44 * d.tone)
material(relief=0.0004, tile_size=0.08, base=surface(albedo=stone, roughness=0.07 + 0.06 * d.tone, height=0.5 + 0.06 * d.height))
