# Pine cone, 8 cm across: woody scales in spiral rows, pale raised navels, grey tips, resin beads
@pixel(units=6, out="height id nav tip")
def cone(x, y):
    best, me, nv, tp = 0, 0, 0, 0
    for k in range(4):
        j = floor(y * 8 / 6) + k - 2
        off = 0.5 * (abs(j) % 2)
        i = floor(x - off + 0.5)
        dx, dy = x - i - off, y - (j + 0.5) * 6 / 8
        t = (dy + 0.5) / 1.02
        if t > 0 and t < 1:
            w = 0.6 * sqrt(max(1 - (2 * t - 1) ** 2 * 0.75, 0)) * (1 - 0.35 * smoothstep(t, 0.6, 1))
            e = min(w - abs(dx), (1 - t) * 0.7) + 0.02 * fbm(x, y, 0.15, 0.15, 5)
            if e > 0:
                r = hypot(dx * 0.75, (t - 0.72))
                u, v = (i + 6) % 6, (j + 8) % 8
                h = 0.12 + 0.55 * t + 0.16 * smoothstep(e, 0, 0.12) + 0.2 * smoothstep(r, 0.17, 0.0) + 0.05 * rnd(u, v, 1)
                if h > best:
                    best, me, nv, tp = h, 1 + u + 6 * v, smoothstep(r, 0.15, 0.06), t
    return best, me, nv, tp
c    = cone()
grey = 0.4         # silver on the tips
r    = tile_random(c.id, seed=2).value
fib  = fbm(freq=40, octaves=6, gain=0.72, seed=3)
d    = fine_detail(id=c.id, size=0.03, specks=0.35, pits=0.3, cracks=0.4, seed=4)
wood = mix("#5a3521", "#a06d42", 0.35 * r + 0.35 * fib + 0.35 * c.tip) * (0.55 + 0.9 * d.tone)
wood = mix(mix(wood, "#a69b8a", c.tip.smoothstep(0.75, 1) * grey), "#c9a878", c.nav * 0.7)
material(relief=0.075, tile_size=0.08, base=surface(albedo=mix("#1f130c", wood, c.height.smoothstep(0.05, 0.22)), roughness=0.78, height=c.height + 0.03 * fib))
