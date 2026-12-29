# Monk cloth, 12 cm across: soft blue in a deep two by two basket
fuzzy = 0.3       # wool or cotton fluff over the threads
faded = 0.25       # paler, washed patches
@pixel(units=40, out="color height id")
def threads(x, y):
    i, j = floor(x), floor(y)
    top = (floor(i / 2) + floor(j / 2)) % 2 == 0
    c, f = (0, 0, 0), x - i
    if top:
        for a, b, col in [(0, 8, "#5e7b95")]:
            if i % 8 >= a and i % 8 < b:
                c = col
    else:
        f = y - j
        for a, b, col in [(0, 8, "#7391a9")]:
            if j % 8 >= a and j % 8 < b:
                c = col
    return c, sqrt(max(1 - ((f - 0.5) / 0.56) ** 2, 0)), 1 + i + 64 * top + 128 * ((j % 7) * (1 - top))
w    = threads()
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=2)
soft = fbm(freq=4, octaves=7, gain=0.62, seed=3)
r    = tile_random(w.id, seed=4).value
slub = max(aniso_noise(scale=(6, 64), octaves=3, gain=0.6, seed=5), aniso_noise(scale=(64, 6), octaves=3, gain=0.6, seed=6)).smoothstep(0.6, 0.9)
body = w.color * (0.6 + 0.24 * w.height + 0.26 * fuzz + 0.1 * r + 0.1 * slub)
body = mix(body, body * 0.6 + "#d8d4cc" * 0.4, soft.smoothstep(0.5, 0.8) * faded)
material(relief=0.005, tile_size=0.12, base=surface(albedo=body, roughness=0.85 + 0.1 * fuzz, height=(0.95 - 0.6 * fuzzy) * w.height + (0.08 + 0.35 * fuzzy) * fuzz + 0.2 * slub))
