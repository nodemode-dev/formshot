# Folk mitten knit, 16 cm across: bright flower crosses packed close, baltic mitten pattern in green, red, gold and white
fluffy = 0.3       # loose fibres
wash   = 0.15       # faded in the wash
chart = [[int(c) for c in r] for r in "3300200000002003 3302000000000203 3320000000000023 0200000000000002 2000000111000000 0001100111001100 0001210111012100 0000110000011000 0000002222200000 0011102232201110 0011102333201110 0011102232201110 0000002222200000 0000110000011000 0001210111012100 0001100111001100 2000000111000000 0200000000000002 3320000000000023 3302000000000203".split()]
tone = ["#28483d", "#e6dcc4", "#b8333a", "#dca53a"]
@helper
def vee(x, y):
    i = floor(x)
    u = abs(x - i - 0.5) * 2
    v = y + 0.8 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.54) ** 2, 0)) * (0.45 + 0.55 * sqrt(max(1 - ((u - 0.52) / 0.56) ** 2, 0)))
    return h, i, j, sin(6.28 * (1.6 * u - 1.1 * f))
@pixel(units=48, out="height id ply color")
def knit(x, y):
    h, i, j, p = vee(x, y * 60 / 48)
    return h, 1 + i % 48 + 48 * (j % 60), p, tone[chart[j % 20][i % 16]]
k    = knit()
dye  = mix(k.color, "#b9b0a2", wash * 0.5)
r    = tile_random(k.id, seed=710).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=104)
slow = fbm(freq=4, octaves=5, gain=0.6, seed=386)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=604)
yarn = dye * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.007, tile_size=0.16, base=surface(albedo=mix(yarn, "#e6decf", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
