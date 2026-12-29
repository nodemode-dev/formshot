# Rice paddy, 1.6 m across: young rice set out in tufts row by row, thin green blades standing in still brown water
row_gap = 0.5      # how tidy the rows are
depth = 0.5        # how deep it is, from flat to strong
@pixel(units=7, out="h id tip")
def tufts(x, y):
    best, me, ti = 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a, b = (i + 7) % 7, (j + 7) % 7
            ja = 0.5 * (1.2 - row_gap)
            dx, dy = x - i - 0.5 - ja * (rnd(a, b, 5061) - 0.5), y - j - 0.5 - ja * (rnd(a, b, 5062) - 0.5)
            q = hypot(dx, dy)
            th = atan2(dy, dx) + 6.2832 * rnd(a, b, 5063)
            for k in range(3):
                nb = 7 + 2 * k
                t = th * nb / 6.2832 + 0.4 * k + 0.12 * sin(4 * q + 6 * rnd(a, b, 5064 + k))
                kk = round(t)
                off = 0.7 * (rnd(kk + 30, a + 7 * b, 5067 + k) - 0.5) * 0.5
                lv = (t - kk - off) * 6.2832 / nb * max(q, 0.03)
                ln = (0.27 + 0.34 * rnd(kk + 30, a + 7 * b, 5070 + k)) * (1 - 0.15 * k)
                w = 0.034 * (1 - q / ln) ** 0.5 * min(1, 0.3 + 5 * q) if q < ln else 0
                if w > 0 and abs(lv) < w:
                    z = 0.2 + 0.6 * sin(3.1416 * clamp(q / ln, 0, 1) ** 0.6 * 0.85) + 0.08 * k - 4 * abs(lv)
                    if z > best:
                        best, me, ti = z, 1 + a + 7 * b + 64 * (k + 3 * floor(5 * rnd(kk + 30, a, 5073))), q / ln
    return best, me, ti
f    = tufts()
r    = tile_random(f.id, seed=5081).value
d    = fine_detail(size=0.03, specks=0.3, pits=0.1, seed=5082)
soft = fbm(freq=3, octaves=5, seed=5083)
rip  = interference(mode="planar", sources=5, freq=16, seed=5084)
scum = colonies(size=0.03, levels=3, amount=0.35, edge=0.7, texture="granular", seed=5085)
water = mix(mix("#6b5c42", "#8f7f60", soft), "#a9ab98", rip.smoothstep(0.6, 0.9) * 0.35)
water = mix(water, "#7f9440", scum.mask * 0.8)
blade = ramp(0.6 * r + 0.4 * f.tip, [(0, "#4a7f2a"), (0.5, "#74a93c"), (1, "#b3cf68")]) * (0.7 + 0.4 * d.tone)
on   = f.h.smoothstep(0.05, 0.2)
material(relief=0.075 * (0.5 + depth), tile_size=1.6, base=surface(albedo=mix(water, blade, on), roughness=mix(0.06 + 0.6 * scum.mask, 0.45, on), height=max(0.03 * rip + 0.02 * scum.mask, f.h)))
