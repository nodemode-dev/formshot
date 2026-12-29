# Hoard of old coins, 20 cm across: gold and silver heaped flat, worn profiles as raised blobs, beaded rims, dirt in the relief
gold = 0.55        # share of gold coins
@pixel(units=6, out="height id low")
def coins(x, y):
    best, me, lw = 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(5):
        for n in range(5):
            i, j = i0 + m - 2, j0 + n - 2
            u, v = (i + 6) % 6, (j + 6) % 6
            for k in range(2):
                q = 20 * k
                cx, cy = i + rnd(u, v, 1 + q), j + rnd(u, v, 2 + q)
                rad = 0.56 + 0.22 * rnd(u, v, 3 + q)
                tx, ty = 0.24 * (rnd(u, v, 4 + q) - 0.5), 0.24 * (rnd(u, v, 5 + q) - 0.5)
                dx, dy = x - cx, y - cy
                r = hypot(dx, dy) / rad * (1 + 0.02 * noise(x, y, 0.3, 0.3, 6 + q))
                if r < 1:
                    an = 6.2832 * rnd(u, v, 7 + q)
                    a, b = (dx * cos(an) + dy * sin(an)) / rad, (dy * cos(an) - dx * sin(an)) / rad
                    t = atan2(b, a) / 6.2832 * 40
                    z = 0.028 * smoothstep(r, 0.9, 0.94) * smoothstep(r, 1.0, 0.97)
                    z += 0.02 * smoothstep(hypot((t - floor(t) - 0.5) * 0.7, (r - 0.84) * 14), 0.55, 0.2)
                    head = hypot(a + 0.02, (b + 0.12) * 0.9) - 0.3
                    neck = max(abs(a + 0.03) - 0.13 - 0.35 * max(b - 0.25, 0), abs(b - 0.35) - 0.3)
                    nose = hypot(a - 0.29, b + 0.08) - 0.07
                    f = min(min(head, neck), nose)
                    z += 0.034 * smoothstep(f, 0.03, -0.05) * (0.8 + 0.4 * fbm(x, y, 0.12, 0.12, 8 + q))
                    h = 0.62 * rnd(u, v, 8 + q) + tx * dx + ty * dy + 0.14 + z
                    if h > best:
                        best, me, lw = h, 1 + u + 6 * v + 36 * k, z
    return best, me, lw
c    = coins()
r, q = tile_random(c.id, seed=1).value, tile_random(c.id, seed=2).value
d    = fine_detail(id=c.id, size=0.02, specks=0.3, pits=0.3, seed=3)
soft = fbm(freq=9, octaves=6, gain=0.65, seed=4)
metal = mix(mix("#b9b8b4", "#dcdbd6", d.tone), mix("#cf9f45", "#efcf82", d.tone), (gold - r).smoothstep(0, 0.001))
dirt = (1 - (c.low / 0.03).clamp()) * soft.smoothstep(0.45, 0.65) * 0.75
grime = dirt.threshold(0.5)
material(relief=0.06, tile_size=0.2, base=surface(albedo=mix(metal * (0.92 + 0.12 * q), "#4a3b28", grime), metallic=1 - grime, roughness=0.26 + 0.2 * d.tone + 0.35 * grime, height=c.height + 0.004 * d.height))
