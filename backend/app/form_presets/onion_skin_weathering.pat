# Spheroidal weathering, 2.5 m across: round core stones wrapped in rotten concentric shells inside rusty crumbling rock
@pixel(units=4, out="edge id u v")
def core(x, y):
    X = x + 0.06 * fbm(x, y, 0.5, 0.5, 228, 4)
    Y = y + 0.06 * fbm(x, y, 0.5, 0.5, 229, 4)
    f1, f2, me, uu, vv = 9, 9, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(X) + i, floor(Y) + j
            a, b = gx % 4, gy % 4
            dx = X - gx - 0.5 - 0.55 * (rnd(a, b, 221) - 0.5)
            dy = Y - gy - 0.5 - 0.55 * (rnd(a, b, 222) - 0.5)
            d = hypot(dx, 1.0 * dy)
            if d < f1:
                t = 6.283 * rnd(a, b, 223)
                f2, f1, me = f1, d, 1 + a + b * 4
                uu, vv = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            elif d < f2:
                f2 = d
    return f2 - f1, me, uu, vv
shells = 0.55      # how far the shells have come loose
c    = core()
r    = tile_random(c.id, seed=222).value
wob  = fbm(freq=9, octaves=6, gain=0.62, seed=224)
e    = c.edge + 0.1 * (wob - 0.5)
ph   = e * 8.5 + r * 2
ring = fract(ph)
crk  = (0.12 - ring).smoothstep(0, 0.12) * (0.62 - e).smoothstep(0, 0.1) * wob.smoothstep(0.32, 0.5)
ball = e.smoothstep(0.55, 0.72)
d    = fine_detail(size=0.02, specks=0.45, pits=0.5, cracks=0.3, seed=226)
g    = rocks(size=0.02, smallest=0.004, large=0.2, amount=1, chunky=0.7, rough=0.7, seed=227)
soil = (0.08 - e).smoothstep(0, 0.08)
sh   = ramp(e, [(0.05, "#8a5b34"), (0.2, "#b5793f"), (0.32, "#c99a5f"), (0.45, "#9c6b45"), (0.6, "#8d7a66"), (0.75, "#72716c")]) * (0.55 + 0.9 * d.tone)
sh   = mix(sh, "#4b3322", crk * 0.8)
h    = 0.75 * e.smoothstep(0, 0.9).pow(0.6) + shells * 0.16 * (1 - ring) * (0.6 - e).smoothstep(0, 0.1) - 0.14 * crk + 0.1 * ball
material(relief=0.12, tile_size=2.5, base=surface(albedo=mix(sh, mix("#7a5232", "#9d6f45", tile_random(g.id, seed=228).value), soil), roughness=0.93, height=mix(h, 0.1 + 0.14 * g.height, soil) + 0.03 * d.height))
