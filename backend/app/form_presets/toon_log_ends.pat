# Toon log pile, 1.4 m across: round log ends stacked like a honeycomb, carved growth rings, one fat split in each, thick bark rims
split = 0.6        # how wide the splits are
@pixel(units=6, out="height id cut bark r")
def logs(x, y):
    best, me, ct, bk, rr = 0, 0, 0, 0, 1
    for n in range(3):
        j = floor(y) + n - 1
        jj = j % 6
        for m in range(3):
            i = floor(x - 0.5 * (jj % 2)) + m - 1
            ii = i % 6
            px, py = x - i - 0.5 - 0.5 * (jj % 2), y - j - 0.5
            rad = 0.5 + 0.06 * (rnd(ii, jj, 341) - 0.5)
            a = atan2(py, px)
            d = hypot(px, py * 0.94) * (1 + 0.035 * cos(3 * a + 6 * rnd(ii, jj, 342)))
            if d < rad:
                lift = 0.55 + 0.3 * rnd(ii, jj, 343)
                q = hypot(px - 0.08 * (rnd(ii, jj, 344) - 0.5), py - 0.08 * (rnd(ii, jj, 345) - 0.5)) * 11 + 0.3 * noise(x, y, 0.5, 0.5, 346)
                g = smoothstep(abs(q - floor(q) - 0.5), 0.26, 0.12) * smoothstep(d, rad - 0.08, rad - 0.1)
                sa = 6.2832 * rnd(ii, jj, 347)
                u, v = px * cos(sa) + py * sin(sa), py * cos(sa) - px * sin(sa)
                s = smoothstep(abs(v) - 0.09 * split * u / 0.4, 0.012, -0.005) * (u > 0) * smoothstep(d, rad - 0.05, rad - 0.08)
                b = smoothstep(d, rad - 0.085, rad - 0.065)
                hh = lift + 0.12 * b - 0.05 * g - 0.4 * s - 0.4 * smoothstep(d, rad - 0.04, rad)
                best, me, ct, bk, rr = max(hh, 0.1), 1 + ii + 6 * jj, max(g * 0.6, s), b, d / rad
    return best, me, ct, bk, rr
s    = logs()
r    = tile_random(s.id, seed=348).value
brush = warp(fbm(freq=9, octaves=3, gain=0.45, seed=349), amount=0.03, freq=8, seed=350)
wood = ramp(r, [(0, "#dcae70"), (0.4, "#e8c088"), (0.7, "#cc9a5e")], interpolation="constant")
wood = mix(wood * 0.9, wood * 1.06, brush.smoothstep(0.46, 0.53))
wood = mix(wood, "#b9824c", s.r.smoothstep(0.55, 0.62) * 0.4)
bark = mix("#6a4330", "#8c5c3c", brush.smoothstep(0.45, 0.55))
col  = mix(mix(wood, "#81502e", s.cut), bark, s.bark)
material(relief=0.07, tile_size=1.4, base=surface(albedo=mix("#33241f", col, s.height.smoothstep(0.02, 0.12)), roughness=0.8 + 0.08 * s.bark, height=s.height))
