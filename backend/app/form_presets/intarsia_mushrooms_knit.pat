# Toadstool jumper knit, 24 cm across: red toadstools with white dots standing in grass, storybook picture knit on soft brown
fluffy = 0.3       # loose fibres
wash   = 0.15       # faded in the wash
chart = [[int(c) for c in r] for r in "000000000000000000 000000222222000000 000022221122220000 000221122222222000 002221122221122200 002222222221122200 022112222222222220 022112221122222220 022222221122221120 002222222222222200 000033333333333000 000000333333000000 000000111111000000 000000111111000000 000000111111000000 000001111111100000 040001111111100400 404041111111044040 044404011104440440 000000000000000000 000000000000000000 222000000000000222 122220000000022221 222222000000221122 221122200002221122 221122200002222222 222222220022112222 122222220022112221 122221120022222221 222222200002222222 333333000000033333 333000000000000333 111000000000000111 111000000000000111 111000000000000111 111100000000001111 111100400040001111 111044040404041111 104440440044404011 000000000000000000".split()]
tone = ["#b79a78", "#efe7d8", "#b83a2f", "#d9c4a5", "#5d7a48"]
@helper
def vee(x, y):
    i = floor(x)
    u = abs(x - i - 0.5) * 2
    v = y + 0.8 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.54) ** 2, 0)) * (0.45 + 0.55 * sqrt(max(1 - ((u - 0.52) / 0.56) ** 2, 0)))
    return h, i, j, sin(6.28 * (1.6 * u - 1.1 * f))
@pixel(units=36, out="height id ply color")
def knit(x, y):
    h, i, j, p = vee(x, y * 40 / 36)
    return h, 1 + i % 36 + 36 * (j % 40), p, tone[chart[j % 40][i % 18]]
k    = knit()
dye  = mix(k.color, "#b9b0a2", wash * 0.5)
r    = tile_random(k.id, seed=159).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=493)
slow = fbm(freq=3, octaves=5, gain=0.6, seed=371)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=489)
yarn = dye * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.011, tile_size=0.24, base=surface(albedo=mix(yarn, "#e6decf", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
