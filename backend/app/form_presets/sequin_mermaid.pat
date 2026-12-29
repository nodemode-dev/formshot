# Sequins, 10 cm across: overlapping discs on tulle that flip from sea-green to rose, each hanging at its own tilt
flip = 0.35        # share of flipped sequins
@pixel(units=16, out="height id px py")
def discs(x, y):
    best, me, bx, by = 0, 0, 0, 0
    h0 = 0.8
    for k in range(4):
        j = floor(y / h0) + k - 2
        jj = (j + 20) % 20
        off = 0.5 * (jj % 2)
        for m in range(2):
            i = floor(x - off) + m
            dx, dy = x - i - off, y - (j + 0.75) * h0
            r = hypot(dx, dy) / 0.58
            if r < 1 and hypot(dx, dy + 0.42) > 0.06:
                h = 0.4 + 0.42 * dy
                if h > best:
                    best, me, bx, by = h, 1 + (i + 16) % 16 + 16 * jj, dx, dy
    return best, me, bx, by
s    = discs()
r, q, u = tile_random(s.id, seed=1).value, tile_random(s.id, seed=2).value, tile_random(s.id, seed=3).value
zone = fbm(freq=2, octaves=3, gain=0.5, seed=4)
over = (zone + 0.18 * (q - 0.5) - 0.68 + 0.5 * flip).smoothstep(0, 0.02)
col  = mix(ramp(r, [(0, "#4fb0a5"), (0.5, "#6cc6c0"), (1, "#8fb8dc")]), ramp(r, [(0, "#e09aa8"), (1, "#f0c0a8")]), over)
cup  = (s.px * s.px + s.py * s.py) * 0.5
on   = s.height.smoothstep(0.02, 0.1)
material(relief=0.022, tile_size=0.1, base=surface(albedo=mix("#a7a3a0", col, on), metallic=on.threshold(0.5), roughness=mix(0.7, 0.12 + 0.1 * u, on), height=s.height + 0.35 * (s.px * (q - 0.5) + s.py * (u - 0.5)) + cup))
