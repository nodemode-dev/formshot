# Ripple crochet blanket, 40 cm across: zigzag rows of upright stitches with small holes in the valleys, seventies waves in brown, orange and cream
fluffy = 0.3       # loose fibres
tone = ["#5a3524", "#a4532a", "#d98436", "#e9b660", "#efe2c6", "#efe2c6", "#e9b660", "#d98436", "#a4532a", "#5a3524", "#5a3524", "#7c8a5a", "#efe2c6", "#7c8a5a", "#5a3524"]
@pixel(units=12, out="height id ply color")
def hook(x, y):
    a = abs((x % 4) / 2 - 1)
    v = y * 1.25 + 1.55 * a
    j = floor(v)
    t = v - j
    u = x * 3
    i = floor(u)
    f = (u - i - 0.5) * 2
    z = sqrt(max(1 - (f / 0.96) ** 2, 0)) * (0.62 + 0.38 * smoothstep(min(t, 1 - t), 0, 0.25))
    q = hypot((1 - a) * 2, t - 0.55) if a > 0.5 else 9
    z = z * smoothstep(q, 0.1, 0.22)
    s = abs(t - 0.95) / 0.13
    if s < 1 and 0.95 * sqrt(1 - s * s) * (0.75 + 0.25 * cos(6.28 * u)) > z:
        z = 0.95 * sqrt(1 - s * s) * (0.75 + 0.25 * cos(6.28 * u))
    return z, 1 + i % 36 + 36 * (j % 15), sin(12 * t + 2.5 * f), tone[j % 15]
k    = hook()
seen = k.height.smoothstep(0.06, 0.22)
r    = tile_random(k.id, seed=740).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=394)
slow = fbm(freq=6, octaves=5, gain=0.6, seed=384)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=702)
yarn = k.color * (0.35 + 0.7 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.018, tile_size=0.4, base=surface(albedo=mix(mix("#241c18", yarn, seen), "#e0d8c8", hair * fluffy * 0.45 * seen), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply * seen + 0.05 * fuzz + 0.03 * hair))
