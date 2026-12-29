# Awning canvas, 30 cm across: one broad and two thin navy stripes on white
fuzzy = 0.25       # wool or cotton fluff over the threads
faded = 0.25       # paler, washed patches
@pixel(units=128, out="color height id")
def threads(x, y):
    i, j = floor(x), floor(y)
    top = (i + j) % 2 == 0
    c, f = (0, 0, 0), x - i
    if top:
        for a, b, col in [(0, 28, "#22355a"), (28, 36, "#e6e2d6"), (36, 40, "#22355a"), (40, 52, "#e6e2d6"), (52, 56, "#22355a"), (56, 64, "#e6e2d6")]:
            if i % 64 >= a and i % 64 < b:
                c = col
    else:
        f = y - j
        for a, b, col in [(0, 8, "#d3cdbf")]:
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
