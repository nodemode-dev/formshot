# Filet crochet lace, 26 cm across: square net with filled squares that draw tulips with two leaves, white cotton curtain or tablecloth
fluffy = 0.3       # loose fibres
rose = [[int(c) for c in r] for r in "0000000000000000 0000000110000000 0011001111001100 0011101111011100 0011111001111100 0011110110111100 0011110110111100 0001110000111000 0000111111110000 0000001111000000 0000000110000000 0111000110001110 0111100110011110 0011110110111100 0000111111110000 0000000110000000".split()]
@pixel(units=32, out="height id ply")
def hook(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i, y - j
    full = rose[(j + 8 * (floor(i / 16) % 2)) % 16][i % 16]
    best, me, ply = 0, 0, 0
    d = min(a, 1 - a) / 0.17
    if d < 1:
        best, me, ply = 0.75 * sqrt(1 - d * d), 1 + round(x) % 32 + 32 * j, sin(16 * b + 3 * a)
    d = min(b, 1 - b) / 0.17
    if d < 1 and 0.85 * sqrt(1 - d * d) > best:
        best, me, ply = 0.85 * sqrt(1 - d * d), 2000 + round(y) % 32 + 32 * floor(x * 2), sin(16 * a + 4 * b)
    if full > 0:
        u = (a - 0.16) / 0.34
        m = floor(u)
        z = 0.95 * sqrt(max(1 - ((u - m - 0.5) / 0.52) ** 2, 0)) * (0.85 + 0.15 * sin(3.14159 * b))
        if z > best:
            best, me, ply = z, 4000 + i * 3 + m + 100 * j, sin(13 * b + 3 * u)
    return best, me, ply
k    = hook()
seen = k.height.smoothstep(0.06, 0.22)
r    = tile_random(k.id, seed=181).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=279)
slow = fbm(freq=5, octaves=5, gain=0.6, seed=145)
hair = scratches(count=300, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=107)
yarn = "#ded6c4" * (0.35 + 0.7 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.007, tile_size=0.26, base=surface(albedo=mix(mix("#3b4148", yarn, seen), "#e0d8c8", hair * fluffy * 0.45 * seen), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply * seen + 0.05 * fuzz + 0.03 * hair))
