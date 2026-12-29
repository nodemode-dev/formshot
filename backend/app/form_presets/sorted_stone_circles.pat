# Sorted stone circles, 8 m across: frost-made rings of heaved stones round smooth domes of bare fine earth, arctic patterned ground
@pixel(units=4, out="edge id u v")
def ring(x, y):
    X = x + 0.14 * fbm(x, y, 0.5, 0.5, 178, 4)
    Y = y + 0.14 * fbm(x, y, 0.5, 0.5, 179, 4)
    f1, f2, me, uu, vv = 9, 9, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(X) + i, floor(Y) + j
            a, b = gx % 4, gy % 4
            dx = X - gx - 0.5 - 0.5 * (rnd(a, b, 171) - 0.5)
            dy = Y - gy - 0.5 - 0.5 * (rnd(a, b, 172) - 0.5)
            d = hypot(dx, 1.0 * dy)
            if d < f1:
                t = 6.283 * rnd(a, b, 173)
                f2, f1, me = f1, d, 1 + a + b * 4
                uu, vv = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            elif d < f2:
                f2 = d
    return f2 - f1, me, uu, vv
stones = 0.5       # width of the stone rings
g    = ring()
r    = tile_random(g.id, seed=172).value
band = (0.2 + 0.28 * stones - g.edge).smoothstep(0, 0.12)
p    = rocks(density=band, size=0.034, smallest=0.006, large=0.35, amount=1, patchy=0.1, chunky=0.6, rough=0.5, rounding=0.2, seed=173)
q, f = tile_random(p.id, seed=174).value, tile_random(p.face, seed=175).value
d    = fine_detail(id=p.id, size=0.02, specks=0.4, pits=0.3, seed=176)
crk  = fractures(mode="network", scale=26, width=0.0018, wiggle=0.4, seed=177).depth
dome = g.edge.smoothstep(0.1, 0.9)
earth = palette(colors=[(0, "#8a7864"), (0.5, "#9b8973"), (1, "#75644f")], size=0.1, seed=178) * (0.55 + 0.75 * d.tone + 0.2 * r)
earth = mix(mix(earth, "#55483a", crk * 0.6), "#6f7350", (0.32 - abs(g.edge - 0.5)).smoothstep(0, 0.2) * fbm(freq=20, octaves=6, gain=0.7, seed=179).smoothstep(0.5, 0.6) * 0.8)
stone = ramp(q, ["#8f918f", "#74777a", "#a9a69d", "#666562", "#94887a"], interpolation="constant") if False else ramp(q, ["#8f918f", "#74777a", "#a9a69d", "#666562", "#94887a"]) * (0.55 + 0.6 * d.tone + 0.25 * f)
on   = 1 - p.ground
material(relief=0.04, tile_size=8, base=surface(albedo=mix(earth, stone, on), roughness=0.92, height=0.55 * dome + 0.12 * band + 0.75 * p.height * on - 0.05 * crk + 0.03 * d.height))
