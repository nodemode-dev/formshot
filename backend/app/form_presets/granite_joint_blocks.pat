# Jointed granite face, 7 m across: rock wall split by two slanting sets of straight joints into stepped blocks, rounded edges, rust seeps
stand = 0.6        # how far the blocks step in and out
@pixel(units=1, out="edge id a b")
def joints(x, y):
    X = x + 0.02 * noise(x, y, 0.35, 0.35, 111) + 0.005 * fbm(x, y, 0.06, 0.06, 112)
    Y = y + 0.02 * noise(x, y, 0.35, 0.35, 113) + 0.005 * fbm(x, y, 0.06, 0.06, 114)
    p, q = 4 * X + 2 * Y, -2 * X + 4 * Y
    i, j = floor(p), floor(q)
    f, g = p - i, q - j
    me = 1 + (i + 2 * j) % 10 + 10 * (i % 2) + 20 * (j % 2)
    e = min(min(f, 1 - f), min(g, 1 - g))
    if rnd(me, 1, 115) > 0.5:
        c = 0.3 + 0.4 * rnd(me, 2, 115)
        z = (f if rnd(me, 3, 115) > 0.5 else g) - c
        e = min(e, abs(z) * 1.0)
        me += 50 * (z > 0)
    return e, me, f, g
b_   = joints()
r, k = tile_random(b_.id, seed=116).value, tile_random(b_.id, seed=117).value
gap  = b_.edge.smoothstep(0.012, 0.035)
rnd_ = b_.edge.smoothstep(0, 0.2).pow(0.5)
face = 0.6 * (b_.a - 0.5) * (r - 0.5) + 0.6 * (b_.b - 0.5) * (k - 0.5)
br   = broken_plates(size=0.14, smallest=0.01, stretch=1.5, stray=1, amount=0.35, small=0.5, seed=118)
d    = fine_detail(id=b_.id, size=0.025, specks=0.8, pits=0.35, cracks=0.3, seed=119)
seep = trickle((1 - gap) * fbm(freq=7, octaves=4, gain=0.6, seed=120).smoothstep(0.5, 0.6), length=0.16, seed=121)
st   = palette(id=b_.id, colors=[(0, "#a1958a"), (0.4, "#b3a595"), (0.7, "#96908a"), (1, "#b99a83")], size=0.15, speckle=0.3, seed=122) * (0.5 + d.tone)
st   = mix(mix(st, "#7c4a2c", seep * 0.55), "#5d5a52", fbm(freq=5, octaves=8, gain=0.68, seed=123).smoothstep(0.55, 0.7) * 0.45)
h    = (0.35 + 0.55 * stand * r + face + 0.22 * rnd_ + 0.1 * br.height) * gap
material(relief=0.075, tile_size=7, base=surface(albedo=mix("#33302d", st, gap), roughness=0.9, height=h + 0.03 * d.height))
