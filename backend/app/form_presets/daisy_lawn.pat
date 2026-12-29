# Daisies in the lawn, 50 cm across: wide-open white daisies with egg-yellow buttons and pink-tipped rays, thick in the short grass
daisies = 0.6      # how many daisies
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
pink = 0.4         # pink on the tips
@pixel(units=6, out="h id vein far")
def flowers(x, y):
    best, me, ve = 0, 0, 0
    q_far = 0
    for lay in range(2):
        s = 2051 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 24) % 6, (j + 24) % 6
                if rnd(a, b, s) < 0.75 * daisies * smoothstep(noise(i + 0.5, j + 0.5, 3, 3, 2080), -0.6, 0.2):
                    dx, dy = px - i - 0.5 - 0.9 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.9 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.52 + 0.2 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        for k in range(2):
                            tt = th * 20 / 6.2832 + 0.5 * k
                            kk = round(tt)
                            lv = (tt - kk) * q * 0.314
                            far = 0.95 - 0.12 * rnd(kk, a + 9 * b, 2060 + k) - 0.05 * k
                            ee = min(0.02 + 0.13 * q - abs(lv) * 0.95, (far - q) * 0.6)
                            if ee > e:
                                e, zz = ee, 0.1 * (1 - q) + 0.05 * k + 0.1 * q * (rnd(kk, a + 9 * b, 2070) - 0.5)
                        if q < 0.3:
                            e, w, zz = 0.2, 1, 0.12 + 0.16 * sqrt(1 - q * q / 0.09)
                        if e > 0:
                            z = 0.1 + 0.14 * lay + 0.7 * 0.14 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 6 * b + 36 * lay, w
                                q_far = q
    return best, me, ve, q_far
w    = flowers()
wr, ws = tile_random(w.id, seed=2090).value, tile_random(w.id, seed=2091).value
a    = plants(habit="grass", count=900, size=0.09, leaf=0.006, fullness=0.7, upright=0.3, dead=0.12, seed=2100)
b    = plants(habit="grass", count=900, size=0.09, leaf=0.006, fullness=0.7, upright=0.2, dead=0.12, seed=2101)
d    = fine_detail(size=0.03, specks=0.3, pits=0.2, seed=2102)
g    = fbm(freq=5, octaves=6, gain=0.6, seed=2103)
ta, tb = tile_random(a.id, seed=2104).value, tile_random(b.id, seed=2105).value
ca   = mix(ramp(ta, [(0, "#3a6424"), (0.6, "#558632"), (1, "#7da548")]), "#b8a566", a.dry * 0.7) * (0.75 + 0.4 * a.tip)
cb   = mix(ramp(tb, [(0, "#3a6424"), (0.6, "#558632"), (1, "#7da548")]) * 0.6, "#8d7d49", b.dry * 0.7)
turf = mix(mix("#33291c" * (0.6 + 0.6 * d.tone), cb, b.leaf), ca, a.leaf)
lawn = max(0.08 * g, max(b.leaf * (0.15 + 0.3 * b.height), a.leaf * (0.32 + 0.35 * a.height)))
on   = w.h.smoothstep(0.02, 0.08)
material(relief=0.02 * (0.5 + depth), tile_size=0.5, base=surface(albedo=mix(turf, mix(mix(mix("#dedfd6", "#f0eeea", d.tone), "#c4708c", w.far.smoothstep(0.7, 1) * pink * wr * (0.5 + ws).clamp()), mix("#c98f1c", "#e8bd35", d.tint), w.vein), on), roughness=mix(0.7, 0.6, on), height=mix(lawn, 0.62 + 0.8 * w.h + 0.05 * w.vein * d.height, on)), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
