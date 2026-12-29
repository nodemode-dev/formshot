# Rubble pile asteroid, 200 m across: boulders of all sizes sunk in coal-grey grit, slumped terraces and shallow craters on a tiny world
@pixel(units=3, out="h")
def dent(x, y):
    h = 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 3, gy % 3
            dx = x - gx - 0.5 - 0.7 * (rnd(a, b, 402) - 0.5)
            dy = y - gy - 0.5 - 0.7 * (rnd(a, b, 403) - 0.5)
            q, w = rnd(a, b, 404), rnd(a, b, 405)
            t = 0.0 + 6.283 * (rnd(a, b, 406) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 3
            s = 0.2 + 0.26 * q
            e = (r + 0.05 * fbm(x, y, 0.3, 0.3, 401)) / s
            if w > 0.35 and e < 1.8:
                h += 0.35 * smoothstep(abs(e - 1.05), 0.55, 0) - 0.75 * smoothstep(e, 1.0, 0.1)
    return h
loose = 0.5        # how many boulders lie around
c    = dent()
soft = fbm(freq=3, octaves=6, gain=0.58, seed=411)
a    = rocks(density=0.28 + 0.6 * loose, size=0.12, smallest=0.018, large=0.12, amount=0.6, patchy=0.6, chunky=0.9, rough=0.7, rounding=0.25, seed=412)
b    = rocks(size=0.018, smallest=0.003, large=0.2, amount=1, patchy=0.3, chunky=0.8, rough=0.6, rounding=0.2, seed=413)
r, q = tile_random(a.id, seed=414).value, tile_random(b.id, seed=415).value
f    = tile_random(a.face, seed=416).value
d    = fine_detail(id=a.id, size=0.02, specks=0.6, pits=0.5, seed=417)
on   = 1 - a.ground
gri  = ramp(q, ["#4a4845", "#5f5c58", "#6d6862", "#3f3e3d"]) * (0.7 + 0.5 * b.height)
bo   = ramp(r, ["#5b5855", "#787471", "#4c4a49", "#8a847c"]) * (0.5 + 0.7 * d.tone + 0.2 * f)
terr = fract(soft * 5 + 0.4 * c)
h    = 0.4 * soft + 0.32 * c + 0.05 * terr + 0.09 * b.height
material(relief=0.055, tile_size=200, base=surface(albedo=mix(gri, bo, on), roughness=0.96, height=h + on * (0.05 + 0.8 * a.height) + 0.01 * d.height))
