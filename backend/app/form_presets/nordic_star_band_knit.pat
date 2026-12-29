# Nordic star knit, 28 cm across: eight-pointed snow stars between toothed borders, ski sweater in deep red and white
fluffy = 0.3       # loose fibres
wash   = 0.15       # faded in the wash
chart = [[int(c) for c in r] for r in "000010000000000000100000 000110100000000010110000 001100110000000110011000 011000111000001110001101 110000111100011110000110 000000111110111110000000 011111111110111111111100 001111111110111111111001 000111111110111111110000 000011111110111111100000 000001111110111111000000 000000000000000000000001 000001111110111111000000 000011111110111111100000 000111111110111111110000 001111111110111111111001 011111111110111111111100 000000111110111110000000 110000111100011110000110 011000111000001110001101 001100110000000110011000 000110100000000010110000 000010000000000000100000 111111111111111111111111 000000000000000000000000 100010001000100010001000 110111011101110111011101 110111011101110111011101 011101110111011101110111 001000100010001000100010 000000000000000000000000 111111111111111111111111".split()]
tone = ["#9c2c31", "#ece4d4"]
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
    return h, 1 + i % 48 + 48 * (j % 64), p, tone[chart[j % 32][i % 24]]
k    = knit()
dye  = mix(k.color, "#b9b0a2", wash * 0.5)
r    = tile_random(k.id, seed=76).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=402)
slow = fbm(freq=6, octaves=5, gain=0.6, seed=72)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=390)
yarn = dye * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.011, tile_size=0.28, base=surface(albedo=mix(yarn, "#e6decf", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
