# Sun-cracked silver timber, 60 cm across: long gaping splits and raised silver fibres on a beam that has stood a century in the desert
splits= 0.55  # how far it has split
warm  = 0.35  # brown showing in the cracks
@pixel(units=1, out="gap lip side")
def dry(x, y):
    gap, lip, side = 0, 0, 0
    X = x + 0.03 * noise(x, y, 0.5, 0.9, 31) + 0.004 * fbm(x, y, 0.06, 0.12, 32, 4)
    for g in range(3):
        n = 7 * 2 ** g
        c = X * n + 0.3 * g
        i = floor(c)
        for m in range(2):
            k = i + m
            u = c - k
            z = y * (1 + g) + rnd(k % n, 1, 33 + g)
            f = z - floor(z)
            L = 0.2 + 0.3 * rnd(k % n, 2, 33 + g)
            s = 1 - ((f - 0.5) / L) ** 2
            if s > 0 and rnd(k % n, 3, 33 + g) < 0.25 + 0.75 * splits:
                w = 0.07 * s * (0.4 + 0.8 * rnd(k % n, 4, 33 + g)) * (0.4 + splits) * (1 + 0.3 * g)
                d = abs(u + 0.1 * noise(x, y, 0.06, 0.1, 37 + g) - 0.15 * rnd(k % n, floor(f * 9), 38))
                gap = max(gap, smoothstep(d, w, w * 0.4) * (1 - 0.25 * g))
                lip = max(lip, smoothstep(d, w * 3 + 0.03, w))
    return gap, lip, 0
c    = dry()
w    = wood_grain(ring_scale=10, ring_warp=0.35, fiber_scale=190, fiber_strength=1, splinters=1, knots=0.15, knot_size=0.022, checks=0.5, direction="y", seed=7496)
d    = fine_detail(size=0.02, specks=0.35, pits=0.2, seed=7490)
soft = fbm(freq=3, octaves=7, gain=0.62, seed=1292)
wood = ramp(w.grain, [(0, "#625c55"), (0.45, "#918a80"), (0.8, "#b9b2a7"), (1, "#d3cdc2")]) * (0.72 + 0.4 * d.tone + 0.2 * soft)
wood = mix(wood, "#8a5f3d", (warm * (0.8 * c.lip + 0.5 * soft.smoothstep(0.5, 0.75))).clamp())
material(relief=0.03, tile_size=0.6, base=surface(albedo=mix(mix(wood, "#2a1e16", c.gap), "#241b15", 0.5 * w.checks), roughness=0.9, height=0.8 + 0.16 * w.height - 0.08 * c.lip * (1 - c.gap) - 0.65 * c.gap))
