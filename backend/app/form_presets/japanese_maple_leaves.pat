# Japanese maple, 40 cm across: small leaves with seven slender pointed fingers, lace on lace, turning from moss green through gold to orange
red = 0.2          # share of deep red leaves
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=5, out="h id vein")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    for lay in range(4):
        s = 1741 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 20) % 5, (j + 20) % 5
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.75 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.75 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.82 + 0.25 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        uu = u + 0.42
                        q = hypot(uu, v)
                        th = atan2(v, uu)
                        k = clamp(round(th / 0.62), -3, 3)
                        tt = th - 0.62 * k
                        far = 1.4 - 0.05 * k * k - 0.07 * abs(k)
                        lu, lv = q * cos(tt) / far, q * sin(tt)
                        wide = 0.2 * sin(3.1416 * clamp(lu, 0, 1) ** 0.95) ** 0.9 * (1 - 0.09 * abs(k)) + 0.012 * sin(lu * 70)
                        e = max(wide - abs(lv), 0.3 - q)
                        w = smoothstep(abs(lv), 0.025, 0.008)
                        if lu > 1:
                            e = 0
                        if uu < 0.05 and abs(v) < 0.018 and u > -1.02:
                            e, w = 0.05, 1
                        zz = -0.25 * abs(lv)
                        if e > 0:
                            z = 0.1 + 0.19 * lay + 0.7 * 0.19 * rnd(a, b, s + 9) + zz + 0.14 * (rnd(a, b, s + 8) - 0.5) * u + 0.1 * (rnd(a, b, s + 7) - 0.5) * v
                            if z > best:
                                best, me, ve = z, 1 + a + 5 * b + 25 * lay, w
    return best, me, ve
f    = foliage()
r, s = tile_random(f.id, seed=1771).value, tile_random(f.id, seed=1772).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=1773)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=1774)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp(r, [(0, "#7f9a35"), (0.25, "#b3a432"), (0.5, "#dba035"), (0.8, "#d8702a"), (1, "#c2452a")]), mix("#8a1f28", "#a8322c", r), (red - s).smoothstep(-0.05, 0.05))
col  = mix(col, "#e5a67a", f.vein * 0.35) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#231a15", "#4a3a2a", g), col, on), roughness=mix(0.92, 0.48 + 0.12 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.035 * (0.5 + depth), tile_size=0.4, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
