# Sulphur volcano moon, 1000 m across: yellow, orange and frosty white plains with black lava lakes, red plume rings and dark flows
@pixel(units=4, out="pit wall ring lava")
def vent(x, y):
    pit, wall, ring, lava = 0, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 4, gy % 4
            dx = x - gx - 0.5 - 0.75 * (rnd(a, b, 183) - 0.5)
            dy = y - gy - 0.5 - 0.75 * (rnd(a, b, 184) - 0.5)
            q, w = rnd(a, b, 185), rnd(a, b, 186)
            t = 0.0 + 6.283 * (rnd(a, b, 187) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 4
            s = 0.07 + 0.13 * q
            n = fbm(x, y, 0.35, 0.35, 181, 4)
            e = hypot(u, v * 1.3) + 0.09 * n
            if w > 0.3:
                pit = max(pit, smoothstep(e, s, s * 0.85))
                wall = max(wall, smoothstep(e, s * 1.5, s))
                ex = hypot(u - 0.15, v * 1.1) + 0.1 * n
                ring = max(ring, smoothstep(abs(ex - s * 3.4), s * 0.9, 0) * smoothstep(q, 0.45, 0.6))
                fl = smoothstep(noise(u / (r + 0.01) * 0.7 + a, v / (r + 0.01) * 0.7 + b, 0.33, 0.33, 182) + 0.25 * n, 0.05, 0.3) * smoothstep(e, s * 4, s * 2.4)
                lava = max(lava, fl)
    return pit, wall, ring, lava
heat = 0.5         # glow of the lava lakes
t    = vent()
a    = colonies(size=0.2, levels=3, amount=0.55, lobes=0.8, edge=0.7, texture="smooth", seed=191)
b    = colonies(size=0.12, levels=3, amount=0.35, lobes=0.6, edge=0.8, texture="smooth", seed=192)
soft = fbm(freq=4, octaves=8, gain=0.64, seed=193)
fine = fbm(freq=80, octaves=5, gain=0.85, seed=194)
crk  = fbm(freq=30, octaves=4, gain=0.6, mode="ridged", seed=195).smoothstep(0.8, 0.95)
pl   = ramp(soft, [(0.28, "#c98a3a"), (0.45, "#dcb84e"), (0.6, "#e6d27a"), (0.78, "#c9b25a")])
pl   = mix(mix(pl, "#e8e4cc", a.mask * 0.7), "#b0713a", b.mask * 0.65)
pl   = mix(pl, "#b5432c", t.ring * 0.75)
pl   = mix(pl, "#4d3b2c", t.lava * 0.8) * (0.8 + 0.4 * fine)
col  = mix(mix(pl, "#6a4a30", t.wall * 0.6), "#26211f", t.pit)
h    = 0.5 + 0.2 * soft + 0.12 * a.mask * a.interior + 0.1 * t.lava + 0.12 * t.wall - 0.6 * t.pit + 0.04 * fine
material(relief=0.02, tile_size=1000, base=surface(albedo=col, roughness=0.88 - 0.4 * t.pit, height=h, emissive=mix("#000000", "#ff6a1a", t.pit * crk) * (3 * heat)))
