# Masking tape in layers, 40 cm across: crepe strips laid across each other, torn ends, one edge lifting
@pixel(units=8, out="height id edge")
def tape(x, y):
    top, me, ee = 0, 0, 1
    for k in range(11):
        an = 3.1416 * (floor(rnd(k, 1, 2) * 4) / 4)
        cx, cy = 8 * rnd(k, 2, 2), 8 * rnd(k, 3, 2)
        dx, dy = x - cx, y - cy
        dx -= 8 * round(dx / 8)
        dy -= 8 * round(dy / 8)
        u, v = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
        ln = 1.6 + 2.0 * rnd(k, 4, 2)
        e = min(0.72 - abs(v), ln - abs(u) + 0.16 * fbm(x, y, 0.35, 0.35, 7))
        if e > 0:
            top, me, ee = top + 1, k + 1, e
    return top, me, ee
t    = tape()
lift = 0.4         # lifting edges
r    = tile_random(t.id, seed=2).value
crepe = aniso_noise(scale=(26, 200), octaves=4, gain=0.7, seed=3)
fine = fbm(freq=110, octaves=4, gain=0.9, seed=4)
on   = t.height.smoothstep(0.2, 0.8)
rim  = t.edge.smoothstep(0.08, 0) * on
card = mix("#8f8a80", "#aaa498", fine)
col  = mix("#cdb27c", "#ead7a8", 0.4 * r + 0.35 * crepe + 0.25 * fine) * (0.9 + 0.04 * t.height)
material(relief=0.004, tile_size=0.4, base=surface(albedo=mix(card, mix(col, "#a98d58", rim * 0.4), on), roughness=0.76 + 0.08 * crepe, height=0.18 * t.height + 0.07 * crepe * on + lift * 0.25 * rim + 0.04 * fine))
