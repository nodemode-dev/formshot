# Bougainvillea, 50 cm across: papery magenta bracts in threes with a net of darker veins, a tiny cream trumpet in the heart of each
orange = 0.15      # share of orange bracts
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=5, out="h id vein heart far")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_heart = 0
    q_far = 0
    for lay in range(3):
        s = 1861 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 20) % 5, (j + 20) % 5
                if rnd(a, b, s) < 0.9:
                    dx, dy = px - i - 0.5 - 0.8 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.8 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.8 + 0.25 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        k = round(th / 2.0944)
                        tt = th - 2.0944 * k
                        lu, lv = q * cos(tt), q * sin(tt)
                        wide = 0.5 * sin(3.1416 * clamp(lu * 0.98, 0, 1) ** 0.85) ** 0.8
                        e = wide - abs(lv) + 0.03 * noise(x, y, 0.15, 0.15, 5)
                        kk = lu * 7 - 5 * abs(lv)
                        w = max(smoothstep(abs(lv), 0.03, 0.008), 0.6 * smoothstep(abs(kk - round(kk)), 0.14, 0.03))
                        zz = 0.5 * lu * lu - 0.35 * abs(lv) * abs(lv) - 0.02 * k
                        if q < 0.13:
                            e, w, zz = 0.2, 0, 0.12
                        if e > 0:
                            z = 0.1 + 0.26 * lay + 0.7 * 0.26 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 5 * b + 25 * lay, w
                                q_heart = smoothstep(q, 0.14, 0.1)
                                q_far = q
    return best, me, ve, q_heart, q_far
f    = foliage()
r, s = tile_random(f.id, seed=1891).value, tile_random(f.id, seed=1892).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=1893)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=1894)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix(ramp(r, [(0, "#a81f66"), (0.5, "#c93484"), (1, "#dd62a0")]), mix("#d9683a", "#e8935c", s), (orange - tile_random(f.id, seed=1889).value).smoothstep(0, 0.02)), "#efe6c0", f.heart)
col  = mix(col, "#8a1450", f.vein * 0.4) * (0.5 + 0.55 * f.h.smoothstep(0.1, 1.1)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#20301a", "#4a6a30", g), col, on), roughness=mix(0.92, 0.62, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.05 * (0.5 + depth), tile_size=0.5, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
