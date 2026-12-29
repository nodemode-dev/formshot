# Navy serge, 10 cm across: uniform twill turned every inch into broad diamonds, shiny where worn
fuzzy = 0.3       # wool or cotton fluff over the threads
faded = 0.25       # paler, washed patches
@pixel(units=128, out="color height id")
def threads(x, y):
    i, j = floor(x), floor(y)
    top = (abs(i % 64 - 32) + abs(j % 64 - 32)) % 4 < 2
    c, f = (0, 0, 0), x - i
    if top:
        for a, b, col in [(0, 8, "#242d44")]:
            if i % 8 >= a and i % 8 < b:
                c = col
    else:
        f = y - j
        for a, b, col in [(0, 8, "#2c3650")]:
            if j % 8 >= a and j % 8 < b:
                c = col
    return c, sqrt(max(1 - ((f - 0.5) / 0.56) ** 2, 0)), 1 + i + 128 * top + 256 * ((j % 7) * (1 - top))
w    = threads()
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=11)
soft = fbm(freq=4, octaves=7, gain=0.62, seed=12)
r    = tile_random(w.id, seed=13).value
body = w.color * (0.6 + 0.24 * w.height + 0.26 * fuzz + 0.1 * r)
body = mix(body, body * 0.6 + "#d8d4cc" * 0.4, soft.smoothstep(0.5, 0.8) * faded)
material(relief=0.0022, tile_size=0.1, base=surface(albedo=body, roughness=0.6 + 0.16 * (1 - w.height) + 0.08 * soft, height=(0.95 - 0.6 * fuzzy) * w.height + (0.08 + 0.35 * fuzzy) * fuzz))
