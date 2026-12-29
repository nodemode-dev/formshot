# Living ship wall, 2 m across: muscle-like bands woven around oval valves, wine red and violet flesh with pale membranes, faint inner pulse
pulse = 0.5        # light inside the valves
@pixel(units=4, out="z val band")
def wall(x, y):
    best, vv = 9, 0
    bx, by = 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a, b = i % 4, j % 4
            px, py = x - i - 0.5 - 0.5 * (b % 2) - 0.3 * (rnd(a, b, 1341) - 0.5), y - j - 0.5 - 0.3 * (rnd(a, b, 1342) - 0.5)
            an = 1.2 * (rnd(a, b, 1343) - 0.5)
            u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            d = hypot(u * 1.5, v) - 0.1 * rnd(a, b, 1344)
            if d < best:
                best, bx, by = d, u, v
    w = 0.05 * noise(x, y, 0.4, 0.4, 1345)
    d = best + w
    lip = smoothstep(abs(d - 0.2), 0.09, 0.0)
    val = smoothstep(d, 0.16, 0.08)
    q = d * 11 + 0.8 * noise(x, y, 0.9, 0.9, 1346)
    fib = 0.5 + 0.5 * cos(6.2832 * q)
    slit = smoothstep(abs(bx), 0.02, 0.005) * smoothstep(abs(by), 0.12, 0.09)
    z = 0.45 + 0.3 * lip - 0.25 * val + 0.13 * fib * smoothstep(d, 0.22, 0.32) + 0.12 * val * (0.5 + 0.5 * cos(atan2(by, bx) * 12)) - 0.2 * slit
    return z, val, fib
s    = wall()
strand = warp(aniso_noise(scale=(40, 40), octaves=4, gain=0.6, seed=1347), amount=0.05, freq=5, seed=1348)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=1349)
vein = warp(fbm(freq=8, octaves=3, gain=0.5, mode="ridged", seed=1350), amount=0.07, freq=5, octaves=3, seed=1351).smoothstep(0.72, 0.95)
col  = ramp((0.5 * s.z + 0.35 * soft + 0.25 * s.band - 0.05), [(0.15, "#3a1c2c"), (0.4, "#7a2f44"), (0.62, "#a8566a"), (0.85, "#d8a09c")])
col  = mix(mix(col, "#5a3a7a", vein * 0.6), "#e8b48c", s.val * 0.5)
material(relief=0.06, tile_size=2.0, base=surface(albedo=col, roughness=0.2 + 0.14 * strand + 0.1 * soft, height=s.z + 0.05 * vein + 0.04 * strand, emissive="#ff7a3a" * s.val * pulse * (0.4 + 0.6 * soft) * 1.2))
