# Olive duck, 12 cm across: tight heavy canvas with thick cross threads
fuzzy = 0.3       # wool or cotton fluff over the threads
faded = 0.25       # paler, washed patches
@pixel(units=60, out="color height id")
def threads(x, y):
    i, j = floor(x), floor(y)
    top = (i + floor(j / 2)) % 2 == 0
    c, f = (0, 0, 0), x - i
    if top:
        for a, b, col in [(0, 8, "#5a5c3a")]:
            if i % 8 >= a and i % 8 < b:
                c = col
    else:
        f = y - j
        for a, b, col in [(0, 8, "#66683f")]:
            if j % 8 >= a and j % 8 < b:
                c = col
    return c, sqrt(max(1 - ((f - 0.5) / 0.56) ** 2, 0)), 1 + i + 72 * top + 144 * ((j % 7) * (1 - top))
w    = threads()
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=9)
soft = fbm(freq=4, octaves=7, gain=0.62, seed=10)
r    = tile_random(w.id, seed=11).value
body = w.color * (0.6 + 0.24 * w.height + 0.26 * fuzz + 0.1 * r)
body = mix(body, body * 0.6 + "#d8d4cc" * 0.4, soft.smoothstep(0.5, 0.8) * faded)
material(relief=0.005, tile_size=0.12, base=surface(albedo=body, roughness=0.85 + 0.1 * fuzz, height=(0.95 - 0.6 * fuzzy) * w.height + (0.08 + 0.35 * fuzzy) * fuzz))
