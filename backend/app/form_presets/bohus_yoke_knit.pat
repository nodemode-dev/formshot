# Swedish yoke knit, 24 cm across: misty shaded bands of angora with flecks and lozenges, sage, sea green, sand and rose melting together
fluffy = 0.8       # loose fibres
wash   = 0.15       # faded in the wash
chart = [[int(c) for c in r] for r in "000000000000 000000000000 101111110111 111110311111 220222422022 222224042222 333153335313 133353315333 444624744642 426444742464 557557775575 573577777357 766677777666 676477777647 467667776676 557535755573 535755753755 444462446444 442464446244 333335153333 333133533313 022222402222 222202222220 101111110111 000000000000 000000000000 111111011111 111011311101 022222402222 222204242220 313353335333 333351335333 442644744644 446444744464 557357775575 375577777557 766677777664 676677777667 667667776676 557555755375 555755755755 444264446424 244464426444 333315353331 313333531333 222220422222 220222222022 111111011111".split()]
tone = ["#4f6f6c", "#6d8b80", "#8fa48e", "#b3b798", "#cfc19c", "#d9b493", "#cc9484", "#9a5a5f"]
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
    h, i, j, p = vee(x, y * 48 / 48)
    return h, 1 + i % 48 + 48 * (j % 48), p, tone[chart[j % 48][i % 12]]
k    = knit()
dye  = mix(k.color, "#b9b0a2", wash * 0.5)
r    = tile_random(k.id, seed=283).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=673)
slow = fbm(freq=3, octaves=5, gain=0.6, seed=551)
hair = scratches(count=1800, length=(0.02, 0.06), width=0.0009, angle_spread=180, curve=1.0, seed=645)
yarn = dye * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.011, tile_size=0.24, base=surface(albedo=mix(yarn, "#e9dfcf", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
