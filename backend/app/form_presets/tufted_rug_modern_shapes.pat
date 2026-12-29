# Tufted rug with cut-out shapes, 1.4 m across: large rounded shapes in terracotta, ochre, sage and cream with carved lines between them, abstract mid-century hand-tufted wool
carved = 0.6       # depth of the lines between the shapes
tone = ["#b5573a", "#d39a3c", "#8a9a78", "#3f4a52", "#e2b8a0", "#7a3f33"]
spots = [(7, 7, 6.4, 5.2, 0.4, 0), (20.5, 6, 5.0, 6.6, 0.2, 2), (15, 13.5, 3.4, 2.4, 0.9, 3), (6.5, 20, 4.2, 6.2, 0.5, 1), (20, 20.5, 6.6, 5.0, -0.5, 4), (21, 21, 3.0, 2.2, -0.5, 5), (13.6, 25.5, 2.0, 2.0, 0, 0), (7.5, 6.5, 2.4, 2.0, 0.4, 4), (27.4, 13.5, 2.2, 3.2, 0.3, 1), (13.6, 4, 1.6, 2.6, 0.2, 1)]
@pixel(units=28, out="height id color")
def shapes(x, y):
    p, q = x + 0.9 * noise(x, y, 9, 9, 341), y + 0.9 * noise(x, y, 9, 9, 342)
    c, me = "#e7dcc6", 1
    near = 9
    for bx, by, rx, ry, turn, k in spots:
        dx, dy = p - bx, q - by
        dx, dy = dx - 28 * round(dx / 28), dy - 28 * round(dy / 28)
        a, b = dx * cos(turn) + dy * sin(turn), dy * cos(turn) - dx * sin(turn)
        d = ((abs(a) / rx) ** 2.6 + (abs(b) / ry) ** 2.6) ** 0.3846 - 1
        d = d * min(rx, ry)
        if k > 9:
            d = max(d, 0 - a)
        if d < 0:
            c, me, near = tone[k % 10], 2 + bx * 3 + by, 0 - d
        else:
            near = min(near, d)
    return smoothstep(near, 0.0, 0.32), me, c
s    = shapes()
w    = worley(scale=140, bend=0.4, seed=343)
tuft = (1 - w.f1).clamp()
r    = tile_random(w.id, seed=344).value
fuzz = fbm(freq=170, octaves=4, gain=1.0, seed=345)
lie  = warp(fbm(freq=4, octaves=4, gain=0.5, seed=346), amount=0.08, freq=4, octaves=3, seed=347).smoothstep(0.42, 0.58)
wool = s.color * (0.55 + 0.25 * tuft + 0.3 * fuzz + 0.14 * r + 0.12 * (lie - 0.5)) * (1 - 0.35 * carved * (1 - s.height))
rise = tile_random(s.id, seed=348).value
material(relief=0.016, tile_size=1.4, base=surface(albedo=wool, roughness=0.95 - 0.03 * lie, height=s.height * carved * (0.6 + 0.4 * rise) + 0.18 * tuft + 0.08 * fuzz))
