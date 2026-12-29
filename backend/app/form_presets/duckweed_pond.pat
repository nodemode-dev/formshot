# Duckweed, 8 cm across: thousands of floating green coins joined in twos and threes, closing over black pond water
cover = 0.7        # how much water is covered
depth = 0.5        # how deep it is, from flat to strong
@pixel(units=14, out="h id e2")
def coins(x, y):
    best, me, ed = 0, 0, 0
    for lay in range(2):
        for m in range(3):
            for n in range(3):
                px, py = x + 0.5 * lay, y + 0.5 * lay
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 14) % 14, (j + 14) % 14
                s = 5421 + 12 * lay
                if noise(i + 0.5, j + 0.5, 4, 4, 5440) + 0.5 * rnd(a, b, s) > 0.75 - 1.15 * cover:
                    ox, oy = px - i - 0.35 - 0.3 * rnd(a, b, s + 1), py - j - 0.35 - 0.3 * rnd(a, b, s + 2)
                    t = 6.2832 * rnd(a, b, s + 3)
                    for k in range(3):
                        t2 = t + 2.0944 * k
                        rad = 0.3 - 0.06 * k
                        dx, dy = ox - 0.24 * cos(t2), oy - 0.24 * sin(t2)
                        r = hypot(dx * cos(t2) + dy * sin(t2), (dy * cos(t2) - dx * sin(t2)) * 1.2) / rad
                        if r < 1 and (k < 2 or rnd(a, b, s + 4) < 0.6):
                            z = 0.35 + 0.2 * rnd(a + 14 * k, b, s + 5) + 0.05 * lay + 0.22 * sqrt(1 - r * r * r)
                            if z > best:
                                best, me, ed = z, 1 + a + 14 * b + 196 * k + 600 * lay, r
    return best, me, ed
f    = coins()
r    = tile_random(f.id, seed=5451).value
d    = fine_detail(id=f.id, size=0.03, specks=0.35, pits=0.15, seed=5452)
soft = fbm(freq=3, octaves=5, seed=5453)
col  = ramp(r, [(0, "#4f8a2a"), (0.5, "#74ad38"), (0.9, "#a9cc55"), (1, "#c9b56a")]) * (0.8 + 0.35 * d.tone) * (1 - 0.25 * f.e2.smoothstep(0.75, 1))
water = mix("#20261d", "#323a2a", soft)
on   = f.h.smoothstep(0.05, 0.25)
material(relief=0.028 * (0.5 + depth), tile_size=0.08, base=surface(albedo=mix(water, col, on), roughness=mix(0.04, 0.34 + 0.1 * d.tone, on), height=f.h + 0.02 * d.height * on))
