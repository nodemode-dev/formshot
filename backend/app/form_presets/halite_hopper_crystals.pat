# Hopper salt crystals, 6 cm across: skeletal cubes of rock salt with stepped sunken faces, crowded on a brine crust
@pixel(units=6, out="h id step deep")
def cube(x, y):
    h, id, step, deep = 0, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 6, gy % 6
            dx = x - gx - 0.5 - 0.85 * (rnd(a, b, 71) - 0.5)
            dy = y - gy - 0.5 - 0.85 * (rnd(a, b, 72) - 0.5)
            q, w = rnd(a, b, 73), rnd(a, b, 74)
            t = 0.0 + 6.283 * (rnd(a, b, 75) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 6
            s = 0.2 + 0.36 * q
            m = max(abs(u), abs(v)) / s
            tl = 0.4 * (u * (w - 0.5) + v * (rnd(a, b, 80) - 0.5)) / s
            if m < 1:
                z = 0.42 + 0.55 * rnd(a, b, 81)
                st = (1 - m) * 6
                k = floor(st)
                e = smoothstep(st - k, 0.0, 0.18)
                hh = z + tl - 0.075 * (k - 1 + e) * (0.4 + 0.9 * w) if m < 0.9 else z + tl + 0.03
                if hh > h:
                    h, id, step = hh, me, smoothstep(abs(st - k - 0.12), 0.12, 0)
                    deep = 1 - m
    return h, id, step, deep
c    = cube()
clear = 0.5        # how glassy the crystals are
r    = tile_random(c.id, seed=82).value
g    = rocks(size=0.03, smallest=0.006, large=0.3, amount=1, chunky=1, rough=0.15, rounding=0, seed=83)
d    = fine_detail(id=c.id, size=0.02, specks=0.3, pits=0.2, seed=84)
f    = tile_random(g.face, seed=85).value
on   = c.h.smoothstep(0.2, 0.3)
salt = ramp(r, ["#e2b9ab", "#ecd2c4", "#d99a8c", "#e6ddd4"]) * (0.72 + 0.3 * d.tone + 0.25 * c.step - 0.25 * c.deep)
bed  = mix("#8d6a5a", "#c9a08c", f)
material(relief=0.08, tile_size=0.06, base=surface(albedo=mix(bed, salt, on), roughness=mix(0.5, 0.12 + 0.3 * (1 - clear) + 0.1 * d.tone, on), height=max(0.42 * g.height, c.h) + 0.01 * d.height))
