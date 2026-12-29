# Lily pads on dark water, 1.5 m across: round notched leaves with radiating veins, a few turning, still water between
turning = 0.25     # share of yellowing pads
@pixel(units=5, out="height id vein rim")
def pads(x, y):
    best, me, ve, ri = 0, 0, 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = (i + 10) % 5, (j + 10) % 5
            cx, cy = i + rnd(u, v, 1), j + rnd(u, v, 2)
            r0 = 0.42 + 0.34 * rnd(u, v, 3)
            dx, dy = x - cx, y - cy
            th = atan2(dy, dx) - 6.2832 * rnd(u, v, 4)
            th -= 6.2832 * round(th / 6.2832)
            r = hypot(dx, dy) * (1 + 0.015 * noise(x, y, 0.3, 0.3, 7))
            if r < r0 and abs(th) > 0.13:
                h = 0.3 + 0.6 * rnd(u, v, 5)
                if h > best:
                    best, me = h, 1 + u + 5 * v
                    ve = smoothstep(abs(sin(9 * th)) * r, 0.02, 0.004) * smoothstep(r, 0.03, 0.1)
                    ri = r / r0
    return best, me, ve, ri
p    = pads()
r, s = tile_random(p.id, seed=2).value, tile_random(p.id, seed=3).value
d    = fine_detail(id=p.id, size=0.04, specks=0.4, pits=0.25, seed=4)
on   = p.height.smoothstep(0.05, 0.25)
leaf = mix(mix("#2f5a2c", "#6b9444", 0.6 * r + 0.4 * d.tint), "#b8a03f", (turning - s).smoothstep(0, 0.03) * (0.4 + 0.6 * p.rim)) * (0.6 + 0.8 * d.tone)
leaf = mix(mix(leaf, "#a9bf77", p.vein * 0.5), "#7a3f2c", p.rim.smoothstep(0.93, 1) * 0.6)
water = mix("#1a211d", "#28342c", fbm(freq=4, octaves=6, seed=5))
material(relief=0.012, tile_size=1.5, base=surface(albedo=mix(water, leaf, on), roughness=mix(0.04, 0.34 + 0.14 * d.tone, on), height=0.6 * p.height + (0.05 * p.vein + 0.1 * p.rim.pow(6) + 0.03 * d.height) * on))
