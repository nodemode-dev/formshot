# Palm trunk, 70 cm across: overlapping stubs of old leaf bases in spiral rows, frayed brown fibre between them
fray = 0.6         # loose fibre between the stubs
@pixel(units=6, out="height id side rim")
def stubs(x, y):
    best, me, sd, rm = 0, 0, 0, 0
    for k in range(4):
        j = floor(y * 8 / 6) + k - 1
        off = 0.5 * (abs(j) % 2)
        i = floor(x - off + 0.5)
        dx, dy = x - i - off, y - (j + 0.5) * 6 / 8
        dx += 0.03 * noise(x, y, 0.5, 0.5, 4)
        w = 0.52 * (1 - 0.55 * smoothstep(-dy, -0.35, 0.5))
        e = w - abs(dx)
        t = 0.42 - dy + 0.03 * fbm(x, y, 0.2, 0.2, 5)
        if e > 0 and dy > -0.42 and t > 0:
            me2 = 1 + (i + 6) % 6 + 6 * ((j + 8) % 8)
            h = 0.35 + 0.5 * (dy + 0.42) / 0.84 + 0.18 * smoothstep(e, 0, 0.25) + 0.05 * rnd(me2, 1, 3)
            if h > best:
                best, me, sd, rm = h, me2, dx / w, smoothstep(t, 0.09, 0.02)
    return best, me, sd, rm
s    = stubs()
r    = tile_random(s.id, seed=2).value
fib  = aniso_noise(scale=(160, 8), octaves=5, gain=0.75, seed=3)
hair = scratches(count=900, length=(0.05, 0.2), width=0.0016, angle=90, angle_spread=50, curve=0.6, seed=4)
d    = fine_detail(id=s.id, size=0.03, specks=0.35, pits=0.25, cracks=0.4, seed=5)
stub = mix("#7a6148", "#b59a78", 0.4 * r + 0.6 * fib) * (0.5 + d.tone)
stub = mix(stub, "#d1b88f", s.rim * 0.6)
mat  = mix("#3a2716", "#8a6238", hair * 0.8 + 0.2 * fib)
on   = s.height.smoothstep(0.2, 0.35)
over = hair * fray * (1 - s.rim) * fbm(freq=8, octaves=4, seed=6).smoothstep(0.5, 0.65)
material(relief=0.06, tile_size=0.7, base=surface(albedo=mix(mat, mix(stub, "#8a6238", over * 0.7), on), roughness=0.88, height=mix(0.2 + 0.12 * hair, s.height + 0.06 * fib + 0.05 * d.height, on)))
