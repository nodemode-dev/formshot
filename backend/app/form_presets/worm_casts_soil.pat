# Earthworm casts, 25 cm across: coiled heaps of fine worm-turned earth on damp ground, each a pile of soft threads
@pixel(units=4, out="h id tb")
def cast(x, y):
    h, id, tb = 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 4, gy % 4
            dx = x - gx - 0.5 - 0.55 * (rnd(a, b, 274) - 0.5)
            dy = y - gy - 0.5 - 0.55 * (rnd(a, b, 275) - 0.5)
            q, w = rnd(a, b, 276), rnd(a, b, 277)
            t = 0.0 + 6.283 * (rnd(a, b, 278) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 4
            if w > 0.22:
                rad = 0.24 + 0.2 * q
                n = 0.06 * fbm(x, y, 0.2, 0.2, 271)
                d = r + n
                f = d / 0.17 + 1.9 * noise(x, y, 0.3, 0.3, 272) + 0.5 * noise(x, y, 0.14, 0.14, 270)
                f = abs(f - floor(f) - 0.5) * 2
                z = smoothstep(d, rad, rad * 0.15) * (0.4 + 0.6 * q)
                if z > 0.001:
                    tube = sqrt(max(0, 1 - f * f))
                    knot = 0.5 + 0.5 * noise(x, y, 0.07, 0.07, 273)
                    k = z * 0.75 + (0.1 + 0.22 * tube * (0.6 + 0.6 * knot)) * smoothstep(z, 0, 0.08)
                    if k > h:
                        h, id, tb = k, me, tube
    return h, id, tb
c    = cast()
damp = 0.5         # damp shine and dark colour
r    = tile_random(c.id, seed=281).value
d    = fine_detail(size=0.025, specks=0.35, pits=0.45, seed=282)
g    = rocks(size=0.03, smallest=0.005, large=0.12, amount=0.9, chunky=0.6, rough=0.8, rounding=0.6, seed=283)
st   = scratches(count=60, length=(0.05, 0.2), width=0.004, angle_spread=180, curve=0.5, profile="round", seed=284).smoothstep(0.3, 0.6)
on   = c.h.smoothstep(0.02, 0.1)
soil = palette(id=g.id, colors=[(0, "#5b4936"), (0.5, "#6d5944"), (1, "#47382a")], size=0.08, seed=285) * (0.55 + 0.9 * d.tone)
worm = ramp(r, ["#6b523b", "#7d6249", "#5a4533"]) * (0.55 + 0.35 * c.tb + 0.5 * d.tone)
col  = mix(mix(soil, "#a08e6a", st * 0.7), worm, on) * (1.15 - 0.4 * damp)
material(relief=0.065, tile_size=0.25, base=surface(albedo=col, roughness=0.94 - 0.35 * damp * on * c.tb, height=max(0.2 * g.height, on * (0.12 + 0.8 * c.h)) + 0.02 * d.height + 0.02 * st))
