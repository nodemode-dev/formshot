# Sea lettuce, 30 cm across: thin wet sheets of clear bright green, ruffled and folded over each other, holes and light shining through
ruffle = 0.6       # how ruffled the sheets are
depth = 0.5        # how deep it is, from flat to strong
@pixel(units=3, out="h id vein fold")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_fold = 0
    for lay in range(4):
        s = 4501 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 12) % 3, (j + 12) % 3
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.75 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.75 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.8 + 0.35 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        far = 0.86 + 0.13 * sin(3 * th + 6 * rnd(a, b, s + 6)) + 0.08 * sin(8 * th + 6 * rnd(a, b, s + 7)) + 0.05 * noise(x, y, 0.15, 0.15, 4515)
                        rel = q / far
                        e = 1 - rel
                        hole = noise(x + 7 * rnd(a, b, s + 8), y, 0.5, 0.5, 4516)
                        if hole > 0.62:
                            e = 0
                        fd = sin(9 * th + 6 * rnd(a, b, s + 9) + 2 * noise(x, y, 0.6, 0.6, 4517))
                        zz = ruffle * 0.22 * fd * rel * rel + 0.08 * noise(x, y, 0.5, 0.5, 4518)
                        w = smoothstep(e, 0.045, 0.01)
                        if e > 0:
                            z = 0.1 + 0.16 * lay + 0.7 * 0.16 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
                                q_fold = fd * rel
    return best, me, ve, q_fold
f    = foliage()
r, s = tile_random(f.id, seed=4521).value, tile_random(f.id, seed=4522).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=4523)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=4524)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp(0.6 * r + 0.4 * s, [(0, "#3f8a24"), (0.5, "#68b030"), (1, "#a3cf4e")]), "#d3e882", f.fold.smoothstep(0.2, 1) * 0.5)
col  = mix(col, "#c9e07c", f.vein * 0.5) * (0.4 + 0.65 * f.h.smoothstep(0.1, 0.8)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#2d3a24", "#4a5238", g), col, on), roughness=mix(0.92, 0.12 + 0.12 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.055 * (0.5 + depth), tile_size=0.3, base=base)
