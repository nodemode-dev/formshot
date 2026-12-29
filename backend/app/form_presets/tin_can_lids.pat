# Tin can lids, 30 cm across: tins stacked on their sides, ribbed lids with a rolled rim and a ring pull, some gold-lacquered
gold = 0.35        # share of gold-lacquered lids
@pixel(units=4, out="height id tab")
def form(x, y):
    q = 4 / 5
    i, j = floor(x), floor(y / q)
    o = 0.0
    best, me, tb = 0, 0, 0
    for k in range(3):
        for n in range(3):
            jj = floor(y) + k - 1
            oo = 0.5 * (abs(jj) % 2)
            ii = floor(x - oo) + n - 1
            c = (ii + 4) % 4 + 4 * ((jj + 4) % 4)
            dx, dy = x - ii - oo - 0.5, y - jj - 0.5
            r = hypot(dx, dy)
            if r < 0.495:
                z = 0.55 + 0.3 * smoothstep(abs(r - 0.462), 0.034, 0.012) - 0.12 * smoothstep(r, 0.44, 0.42)
                z += 0.05 * cos(r * 80) * smoothstep(r, 0.26, 0.29) * smoothstep(r, 0.42, 0.4)
                a = 6.2832 * rnd(c, 1, 824)
                u, v = dx * cos(a) + dy * sin(a), dy * cos(a) - dx * sin(a)
                if rnd(c, 2, 831) < 0.6:
                    ring = abs(hypot(u * 0.8, v) - 0.085)
                    lev = box(u - 0.17, v, 0.09, 0.045, 0.03)
                    d = min(ring - 0.026, lev)
                    if d < 0:
                        z, tb = 0.6 + 0.12 * smoothstep(-d, 0, 0.02), 1
                    s = hypot(u - 0.2, v)
                    if s < 0.028:
                        z = 0.78
                best, me = z, 1 + c
    return best, me, tb
m    = form()
r, s = tile_random(m.id, seed=838).value, tile_random(m.id, seed=845).value
on   = m.height.threshold(0.1)
hair = aniso_noise(scale=(5, 300), octaves=3, gain=0.8, seed=852)
soft = fbm(freq=6, octaves=8, gain=0.68, seed=859)
rust = (soft - 0.2 * m.height - 0.52).smoothstep(0, 0.06)
lid  = mix(mix("#b3b6b8", "#e2e4e4", 0.4 * hair + 0.4 * s + 0.2 * soft), mix("#cfa552", "#efd592", 0.5 * hair + 0.5 * s), (gold - r).threshold(0) * (1 - m.tab))
material(relief=0.06, tile_size=0.3, base=surface(albedo=mix("#242628", mix(lid, "#96714f", rust * 0.7), on), metallic=on, roughness=mix(0.8, 0.2 + 0.12 * hair + 0.2 * rust, on), height=m.height))
