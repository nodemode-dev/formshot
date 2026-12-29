# Overlapping argyle knit, 22 cm across: soft diamonds that slide over each other with a darker lozenge where they cross, teal, mint and sand
fluffy = 0.3       # loose fibres
wash   = 0.15       # faded in the wash
chart = [[int(c) for c in r] for r in "000022222333333322222000 000222223333333332222200 002222223333333332222220 002222233333333333222220 022222333333333333322222 222223333333133333332222 222223333331113333332222 222233333331113333333222 222333333311111333333322 223333333111111133333332 223333331111111113333332 233333331111111113333333 333333311111011111333333 333333111110001111133333 333331111110001111113333 333331111100000111113333 333311111000000011111333 333331111100000111113333 333331111110001111113333 333333111110001111133333 333333311111011111333333 233333331111111113333333 223333331111111113333332 223333333111111133333332 222333333311111333333322 222233333331113333333222 222223333331113333332222 222223333333133333332222 022222333333333333322222 002222233333333333222220 002222223333333332222220 000222223333333332222200".split()]
tone = ["#e0d5bf", "#7fa59a", "#d79a66", "#34545a"]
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
r    = tile_random(k.id, seed=225).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=139)
slow = fbm(freq=5, octaves=5, gain=0.6, seed=773)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=455)
yarn = dye * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.011, tile_size=0.22, base=surface(albedo=mix(yarn, "#e6decf", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
