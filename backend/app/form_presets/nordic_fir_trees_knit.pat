# Fir tree knit, 26 cm across: snowy fir forest, rows of trees set between each other with single snowflakes, night blue and pine
fluffy = 0.3       # loose fibres
wash   = 0.15       # faded in the wash
chart = [[int(c) for c in r] for r in "0000000000000000 0000000100000000 0000000100000000 0000001110000000 0000011111000000 0000001110000000 0000011111000000 0000111111100000 0000011111000000 0000111111100000 0001111111110000 0000111111100000 0001111111110002 0011111111111000 0000000300000000 0000000300000020 0000000000000000 0002000000000000 0000000000000001 0000000000000001 1000000000000011 1100000000000111 1000000000000011 1100000000000111 1110000000001111 1100000000000111 1110000000001111 1111000000011111 1110000020001111 1111000000011111 1111100000111111 0000000000000003".split()]
tone = ["#2f4560", "#7da287", "#e9e6db", "#8a6a4b"]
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
    h, i, j, p = vee(x, y * 64 / 48)
    return h, 1 + i % 48 + 48 * (j % 64), p, tone[chart[j % 32][i % 16]]
k    = knit()
dye  = mix(k.color, "#b9b0a2", wash * 0.5)
r    = tile_random(k.id, seed=617).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=531)
slow = fbm(freq=5, octaves=5, gain=0.6, seed=669)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=303)
yarn = dye * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.011, tile_size=0.26, base=surface(albedo=mix(yarn, "#e6decf", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
