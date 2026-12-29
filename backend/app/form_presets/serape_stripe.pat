# Striped blanket cloth, 30 cm across: hot bands of pink, orange, green and blue
fuzzy = 0.5       # wool or cotton fluff over the threads
faded = 0.25       # paler, washed patches
@pixel(units=128, out="color height id")
def threads(x, y):
    i, j = floor(x), floor(y)
    top = (i + j) % 4 < 3
    c, f = (0, 0, 0), x - i
    if top:
        for a, b, col in [(0, 14, "#b52f55"), (14, 18, "#efe3c8"), (18, 30, "#d9782d"), (30, 34, "#23313f"), (34, 46, "#2f7a63"), (46, 50, "#efe3c8"), (50, 64, "#2d5a92")]:
            if i % 64 >= a and i % 64 < b:
                c = col
    else:
        f = y - j
        for a, b, col in [(0, 8, "#4a3a34")]:
            if j % 8 >= a and j % 8 < b:
                c = col
    return c, sqrt(max(1 - ((f - 0.5) / 0.56) ** 2, 0)), 1 + i + 128 * top + 256 * ((j % 7) * (1 - top))
w    = threads()
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=2)
soft = fbm(freq=4, octaves=7, gain=0.62, seed=3)
r    = tile_random(w.id, seed=4).value
body = w.color * (0.6 + 0.24 * w.height + 0.26 * fuzz + 0.1 * r)
body = mix(body, body * 0.6 + "#d8d4cc" * 0.4, soft.smoothstep(0.5, 0.8) * faded)
material(relief=0.003, tile_size=0.3, base=surface(albedo=body, roughness=0.85 + 0.1 * fuzz, height=(0.95 - 0.6 * fuzzy) * w.height + (0.08 + 0.35 * fuzzy) * fuzz))
