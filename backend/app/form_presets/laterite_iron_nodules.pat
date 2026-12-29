# Laterite with iron nodules, 40 cm across: pea-shaped rust-red pisoliths in ochre clay, many cut open to show onion skins
@pixel(units=8, out="h id cut ring")
def pea(x, y):
    h, me2, cut, ring = 0, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 8, gy % 8
            dx = x - gx - 0.5 - 0.75 * (rnd(a, b, 31) - 0.5)
            dy = y - gy - 0.5 - 0.75 * (rnd(a, b, 32) - 0.5)
            q, w = rnd(a, b, 33), rnd(a, b, 34)
            t = 0.0 + 6.283 * (rnd(a, b, 35) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 8
            rad = 0.22 + 0.3 * q
            e = rad - r * (1 + 0.12 * noise(x, y, 0.3, 0.3, 21)) + 0.02 * fbm(x, y, 0.1, 0.1, 22)
            if e > 0:
                dome = sqrt(max(0, 1 - (1 - e / rad) ** 2)) * (0.55 + 0.45 * w) if w > 0.42 else 0.34 + 0.05 * q
                if dome > h:
                    h, me2, cut = dome, me, 0 if w > 0.42 else 1
                    ring = 0.5 + 0.5 * cos(e * 58 + 5 * q + 0.8 * noise(x, y, 0.4, 0.4, 23))
    return h, me2, cut, ring
s    = pea()
wash = 0.5         # yellow clay washed over the nodules
d    = fine_detail(id=s.id, size=0.03, specks=0.5, pits=0.4, seed=33)
r    = tile_random(s.id, seed=34).value
soft = fbm(freq=5, octaves=8, gain=0.66, seed=35)
clay = palette(colors=[(0, "#b5793a"), (0.5, "#c98d4b"), (0.8, "#a6602f"), (1, "#d6a868")], size=0.12, seed=36) * (0.5 + d.tone)
iron = ramp(r, ["#5c2a20", "#7c3524", "#934429", "#6a3a35"]) * (0.55 + 0.9 * d.tone)
iron = mix(iron, mix("#4a2620", "#b7683a", s.ring), s.cut * 0.8)
film = (soft - 0.72 + 0.45 * wash).smoothstep(0, 0.15) * 0.6
on   = s.h.smoothstep(0.03, 0.12)
material(relief=0.05, tile_size=0.4, base=surface(albedo=mix(clay, iron, on * (1 - film)), roughness=0.92 - 0.25 * on * (1 - film) * (1 - s.cut), height=max(s.h, 0.12 + 0.3 * soft) + 0.05 * d.height))
