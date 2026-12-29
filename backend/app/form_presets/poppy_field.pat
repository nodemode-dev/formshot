# Poppy field, 80 cm across: crumpled scarlet poppies with black hearts, swaying over grey-green feathery stalks and ears
poppies = 0.65     # how many poppies
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=5, out="h id vein black pod")
def flowers(x, y):
    best, me, ve = 0, 0, 0
    q_black = 0
    q_pod = 0
    for lay in range(2):
        s = 2121 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 20) % 5, (j + 20) % 5
                if rnd(a, b, s) < 0.05 + 0.5 * poppies:
                    dx, dy = px - i - 0.5 - 0.9 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.9 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.68 + 0.27 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        far0 = 0.03 * noise(x, y, 0.12, 0.12, 2121)
                        for k in range(2):
                            tt = th - 3.1416 * round((th - 1.5708 * k) / 3.1416) - 1.5708 * k
                            far = 0.95 - 0.1 * k - 0.32 * smoothstep(abs(tt), 0.75, 1.35) + far0 + 0.03 * sin(tt * 9)
                            if far - q > e and abs(tt) < 1.35:
                                e = far - q
                                zz = 0.3 * q * q + 0.1 * k + 0.05 * sin(tt * 17 + 5 * q + 9 * rnd(a, b, s + 6)) * q
                                w = 0.35 * smoothstep(abs(sin(tt * 17 + 4 * noise(x, y, 0.4, 0.4, 5))), 0.4, 0)
                        if q < 0.2:
                            e, zz = 0.2, 0.18 + 0.06 * abs(sin(4 * th))
                        if e > 0:
                            z = 0.1 + 0.2 * lay + 0.7 * 0.2 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 5 * b + 25 * lay, w
                                q_black = smoothstep(q, 0.45, 0.25)
                                q_pod = smoothstep(q, 0.2, 0.17)
    return best, me, ve, q_black, q_pod
w    = flowers()
wr   = tile_random(w.id, seed=2140).value
a    = plants(habit="grass", count=700, size=0.12, leaf=0.005, fullness=0.7, upright=0.3, dead=0.35, seed=2150)
b    = plants(habit="grass", count=700, size=0.12, leaf=0.005, fullness=0.7, upright=0.2, dead=0.35, seed=2151)
d    = fine_detail(size=0.03, specks=0.3, pits=0.2, seed=2152)
g    = fbm(freq=5, octaves=6, gain=0.6, seed=2153)
ta, tb = tile_random(a.id, seed=2154).value, tile_random(b.id, seed=2155).value
ca   = mix(ramp(ta, [(0, "#4f6a3e"), (0.6, "#6d8a52"), (1, "#98a96c")]), "#b8a566", a.dry * 0.7) * (0.75 + 0.4 * a.tip)
cb   = mix(ramp(tb, [(0, "#4f6a3e"), (0.6, "#6d8a52"), (1, "#98a96c")]) * 0.6, "#8d7d49", b.dry * 0.7)
turf = mix(mix("#33291c" * (0.6 + 0.6 * d.tone), cb, b.leaf), ca, a.leaf)
lawn = max(0.08 * g, max(b.leaf * (0.15 + 0.3 * b.height), a.leaf * (0.32 + 0.35 * a.height)))
on   = w.h.smoothstep(0.02, 0.08)
material(relief=0.07 * (0.5 + depth), tile_size=0.8, base=surface(albedo=mix(turf, mix(mix(mix("#a81a14", "#d43a20", 0.6 * wr + 0.4 * w.h), "#7a0f10", w.vein), mix("#262123", "#8a9a68", w.pod), w.black), on), roughness=mix(0.7, 0.5, on), height=mix(lawn, 0.5 + 0.7 * w.h, on)), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
