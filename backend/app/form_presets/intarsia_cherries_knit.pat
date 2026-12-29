# Cherry jumper knit, 20 cm across: pairs of red cherries with leaves on cream, sweet retro cardigan knit
fluffy = 0.3       # loose fibres
wash   = 0.15       # faded in the wash
chart = [[int(c) for c in r] for r in "0000000000000000 0000000033000000 0000000333300000 0000003333000000 0000001300000000 0000010010000000 0000100010000000 0000100001000000 0002200001000000 0022220022000000 0242222022220000 0222222242222000 0222222222222000 0022220222222000 0002200022220000 0000000000000000 0000000000000000 3300000000000000 3330000000000003 3300000000000033 0000000000000013 1000000000000100 1000000000001000 0100000000001000 0100000000022000 2200000000222200 2222000002422220 4222200002222222 2222200002222222 2222200000222202 2222000000022000 0000000000000000".split()]
tone = ["#efe4d2", "#6b5a37", "#b52a35", "#5a8a4e", "#eec5bd"]
@helper
def vee(x, y):
    i = floor(x)
    u = abs(x - i - 0.5) * 2
    v = y + 0.8 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.54) ** 2, 0)) * (0.45 + 0.55 * sqrt(max(1 - ((u - 0.52) / 0.56) ** 2, 0)))
    return h, i, j, sin(6.28 * (1.6 * u - 1.1 * f))
@pixel(units=32, out="height id ply color")
def knit(x, y):
    h, i, j, p = vee(x, y * 32 / 32)
    return h, 1 + i % 32 + 32 * (j % 32), p, tone[chart[j % 32][i % 16]]
k    = knit()
dye  = mix(k.color, "#b9b0a2", wash * 0.5)
r    = tile_random(k.id, seed=660).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=810)
slow = fbm(freq=6, octaves=5, gain=0.6, seed=704)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=286)
yarn = dye * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.012, tile_size=0.2, base=surface(albedo=mix(yarn, "#e6decf", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
