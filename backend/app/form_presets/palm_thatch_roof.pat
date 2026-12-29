# Palm thatch, 1.4 m across: folded palm leaves in close rows, long split tips hanging loose over each other, sun-dried beach hut
dry = 0.5          # how brown the leaves are
ragged = 0.6       # torn and missing tips
@pixel(units=16, out="h1 id mid down")
def lay(x, y):
    best, me, md, dn = -9, 0, 0, 0
    for k in range(4):
        r = y / 2.6666667
        j = floor(r) - k
        jj = (j + 6) % 6
        f = r - j
        for q in range(2):
            u = x * 2.5 + 0.5 * (jj % 2) + 9 * rnd(jj, 1, 3) + 0.5 * q
            sw = 0.9 * noise(x, y, 4, 40, 20 + jj) * f
            u = u + sw + 40
            i = floor(u) % 40
            a = u - floor(u) - 0.5 + 0.35 * (rnd(i + 40 * q, jj, 4) - 0.5) * f
            ln = 3.1 - 1.5 * ragged * rnd(i + 40 * q, jj, 5)
            wd = 0.62 * (1 - 0.75 * smoothstep(f, ln - 1.2, ln))
            e = min(wd - abs(a), ln - f)
            if e > 0:
                h = 0.30 * f + 0.22 * rnd(i + 40 * q, jj, 6) + 0.13 * (1 - abs(a) / 0.62)
                if h > best:
                    best, me, md, dn = h, 1 + i + 40 * q + 80 * jj, abs(a), f / ln
    return max(best, 0), me, md, dn
w    = lay()
own  = tile_random(w.id, seed=1531).value
rib  = aniso_noise(scale=(300, 6), octaves=3, seed=1532)
d    = fine_detail(id=w.id, size=0.03, specks=0.3, pits=0.2, seed=1533)
wall = ramp((own + 0.3 * (dry - 0.5)).clamp(), [(0, "#a59a5e"), (0.3, "#c2a565"), (0.6, "#a88552"), (0.85, "#846544"), (1, "#d2bd8a")]) * (0.45 + 0.5 * rib + 0.5 * d.tone)
wall = mix(wall, "#5a432c", 0.5 * w.down.smoothstep(0.75, 1)) * (0.45 + 0.7 * w.h1.smoothstep(0.1, 0.9))
wall = mix(wall, "#e0cf9e", 0.35 * w.mid.smoothstep(0.05, 0.0))
material(relief=0.06, tile_size=1.4, base=surface(albedo=wall, roughness=0.8, height=w.h1 + 0.05 * rib + 0.02 * d.height))
