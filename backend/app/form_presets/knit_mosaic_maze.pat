# Slip-stitch mosaic knit, 20 cm across: maze of upright and level lines, two-colour mosaic knitting in ink and chalk
fluffy = 0.3       # loose fibres
wash   = 0.15       # faded in the wash
chart = [[int(c) for c in r] for r in "1111111111111111 1000000100000001 1011110101111101 1010010101000101 1010110101010101 1010000001010001 1011111111011111 1000000000000001 1111111111111111 0000000110000001 0111110110111101 0100010110100101 0101010110101101 0101000110100000 1101111110111111 0000000110000000".split()]
tone = ["#dcd3c0", "#33384a"]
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
    return h, 1 + i % 32 + 32 * (j % 32), p, tone[chart[j % 16][i % 16]]
k    = knit()
dye  = mix(k.color, "#b9b0a2", wash * 0.5)
r    = tile_random(k.id, seed=716).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=322)
slow = fbm(freq=6, octaves=5, gain=0.6, seed=840)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=54)
yarn = dye * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.012, tile_size=0.2, base=surface(albedo=mix(yarn, "#e6decf", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
