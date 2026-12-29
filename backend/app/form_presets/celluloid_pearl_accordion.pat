# Pearl celluloid, 12 cm across: mother of pearl plastic of old accordions and drums, folded silky plates catching the light, rose grey
sheen = 0.6        # strength of the pearl sheen
gloss = 0.5        # how glossy it is
w    = worley(scale=9, bend=0.75, stretch=3, along="x", seed=576)
v    = worley(scale=16, bend=0.75, stretch=2, along="x", seed=584)
@pixel(units=1, out="silk edge")
def silk(x, y):
    r1, r2 = rnd(w.id * 991, 1, 3), rnd(v.id * 977, 2, 3)
    a1, a2 = 3.1416 * (r1 - 0.5) * 0.8, 3.1416 * (r2 - 0.5) * 0.8
    s1 = sin(6.2832 * (x * round(10 * sin(a1)) + y * round(10 * cos(a1))) + 6 * r1 + 2.5 * noise(x, y, 0.2, 0.1, 595))
    s2 = sin(6.2832 * (x * round(14 * sin(a2)) + y * round(14 * cos(a2))) + 6 * r2 + 2.5 * noise(x, y, 0.2, 0.1, 602))
    return 0.5 + 0.3 * s1 + 0.2 * s2, smoothstep(w.border, 0.06, 0.0)
p    = silk()
r    = tile_random(w.id, seed=611).value
soft = fbm(freq=6, octaves=6, gain=0.62, seed=619)
lum  = 0.45 * p.silk + 0.3 * r + 0.15 * tile_random(v.id, seed=630).value + 0.15 * soft
material(relief=0.0008, tile_size=0.12, base=surface(albedo=mix("#c2b3b4", ramp(lum, [(0.1, "#86797f"), (0.35, "#b9a4a8"), (0.6, "#e0cfcc"), (0.85, "#f0ebe4")]), 0.3 + sheen) * (1 - 0.18 * p.edge),
    roughness=((0.07 + 0.1 * (1 - p.silk)) * (1.5 - gloss)).clamp(0.02, 1), height=0.5 + 0.12 * p.silk + 0.2 * soft))
