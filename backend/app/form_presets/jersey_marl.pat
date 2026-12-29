# Grey marl jersey, 8 cm across: small V stitches in upright rows, dark and light fibres mixed in every loop
fuzzy = 0.4        # loose fibre on top
@pixel(units=36, out="height id tone")
def stitch(x, y):
    best, me, tt = 0, 0, 0
    i = floor(x)
    a = x - i - 0.5
    side = 1
    if a < 0:
        side = -1
    u = abs(a) * 2
    v = y + 0.75 * u * 1.0 + 0.0
    v = y - 0.75 * u
    j = floor(v)
    f = v - j - 0.5
    w = u - 0.5
    h = sqrt(max(1 - (f / 0.56) ** 2, 0)) * (0.55 + 0.45 * sqrt(max(1 - (w / 0.56) ** 2, 0)))
    return h, 1 + (i + 36) % 36 + 36 * ((j + 72) % 36), 0.5 + 0.5 * noise(x * 1.0 + side * f, y, 0.25, 0.12, 4)
k    = stitch()
r    = tile_random(k.id, seed=2).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=3)
hair = scratches(count=900, length=(0.01, 0.05), width=0.0011, angle_spread=180, curve=1.0, seed=4)
mix_ = fbm(freq=80, octaves=4, gain=0.9, seed=5)
yarn = mix("#55575b", "#c3c4c5", (0.45 * k.tone + 0.35 * mix_ + 0.25 * r)) * (0.5 + 0.55 * k.height)
material(relief=0.014, tile_size=0.08, base=surface(albedo=mix(yarn, "#c9c9c9", hair * fuzzy * 0.6), roughness=0.92, height=0.85 * k.height + 0.08 * fuzz + 0.1 * hair * fuzzy))
