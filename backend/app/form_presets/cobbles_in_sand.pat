# Cobbles sunk in sand, 1.4 m across: scattered round cobbles half buried in wind-blown sand, a tail of sand and a scoured hollow at each
@pixel(units=5, out="h id tail scour")
def stone(x, y):
    h, id, tail, scour = 0, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 5, gy % 5
            dx = x - gx - 0.5 - 0.65 * (rnd(a, b, 33) - 0.5)
            dy = y - gy - 0.5 - 0.65 * (rnd(a, b, 34) - 0.5)
            q, w = rnd(a, b, 35), rnd(a, b, 36)
            t = 0.0 + 6.283 * (rnd(a, b, 37) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 5
            if w > 0.3:
                A = 0.17 + 0.2 * q
                B = A * (0.65 + 0.3 * w)
                e = hypot(u / A, v / B) + 0.07 * noise(x, y, 0.25, 0.25, 31)
                if e < 1:
                    z = sqrt(1 - e ** 2.4) * (0.45 + A * 1.6)
                    if z > h:
                        h, id = z, me
                scour = max(scour, smoothstep(hypot(dx + A * 0.7, dy) / A, 1.7, 0.7))
                if dx > 0:
                    tail = max(tail, smoothstep(abs(dy), A * 0.9 * smoothstep(dx, A * 5, 0), 0) * smoothstep(dx, A * 5, A) * (0.4 + A))
    return h, id, tail, scour
s    = stone()
buried = 0.4       # how deep the stones sit
r    = tile_random(s.id, seed=41).value
sand = fbm(freq=128, octaves=5, gain=1.0, seed=42)
rip  = warp(waves(shape="sine", freq=(24, 3)), amount=0.04, freq=4, octaves=3, seed=43)
soft = fbm(freq=4, octaves=5, gain=0.5, seed=44)
d    = fine_detail(id=s.id, size=0.03, specks=0.6, pits=0.35, cracks=0.2, seed=45)
bed  = 0.32 * buried + 0.15 * soft + 0.55 * s.tail - 0.22 * s.scour + 0.05 * rip * (1 - s.tail) * (1 - s.scour) + 0.02 * sand
st   = s.h * 0.9 + 0.02 * d.height
on   = (st - bed).smoothstep(0, 0.02)
rock = ramp(r, ["#6e6a66", "#a05f45", "#b8ab98", "#7f8580", "#8f7a66", "#54565a"]) * (0.55 + 0.9 * d.tone)
col  = palette(colors=[(0, "#c9a878"), (0.5, "#d6b98c"), (1, "#bb9865")], size=0.15, speckle=0.4, seed=46) * (0.65 + 0.6 * sand)
material(relief=0.05, tile_size=1.4, base=surface(albedo=mix(col, rock, on), roughness=0.92 - 0.25 * on, height=max(st, bed)))
