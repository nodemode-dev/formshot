# Madras check, 30 cm across: loose bright checks in coral, yellow and blue
fuzzy = 0.3       # wool or cotton fluff over the threads
faded = 0.25       # paler, washed patches
@pixel(units=128, out="color height id")
def threads(x, y):
    i, j = floor(x), floor(y)
    top = (i + j) % 2 == 0
    bands = [(0, 14, "#d9654f"), (14, 18, "#f0e2c0"), (18, 30, "#e0b24a"), (30, 34, "#2f5f7d"), (34, 48, "#6fa3a8"), (48, 52, "#f0e2c0"), (52, 64, "#c14a64")]
    k, f = j % 64, y - j
    if top:
        k, f = i % 64, x - i
    c = (0, 0, 0)
    for a, b, col in bands:
        if k >= a and k < b:
            c = col
    return c, sqrt(max(1 - ((f - 0.5) / 0.56) ** 2, 0)), 1 + i + 128 * top + 256 * ((j % 7) * (1 - top))
w    = threads()
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=2)
soft = fbm(freq=4, octaves=7, gain=0.62, seed=3)
r    = tile_random(w.id, seed=4).value
body = w.color * (0.6 + 0.24 * w.height + 0.26 * fuzz + 0.1 * r)
body = mix(body, body * 0.6 + "#d8d4cc" * 0.4, soft.smoothstep(0.5, 0.8) * faded)
material(relief=0.003, tile_size=0.3, base=surface(albedo=body, roughness=0.85 + 0.1 * fuzz, height=(0.95 - 0.6 * fuzzy) * w.height + (0.08 + 0.35 * fuzzy) * fuzz))
