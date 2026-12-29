# Dotted Swiss, 8 cm across: sheer crisp lawn with woven tufts clipped short at both ends, white dots on mint green
fluff = 0.3       # soft fibres over the threads
pal = ["#a9d3bd", "#bfe0cd", "#f0eee6"]
@pixel(units=80, out="color height id side twist open")
def cloth(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    n = floor(y / 16)
    px = x - 16 * floor(x / 16 - 0.5 * (n % 2)) - 8 - 8 * (n % 2)
    py = y - 16 * n - 8
    dot = (abs(px) < 3.9 * sqrt(max(1 - ((floor(py) + 0.5) / 4) ** 2, 0)) + 0.5 * rnd(j, n, 641) and abs(py) < 4)
    if dot:
        c = y - floor(y) - 0.5
        f = x * 1.0
        return pal[2], 0.6 + 0.4 * sqrt(max(1 - (c / 0.55) ** 2, 0)) * (1 - 0.35 * (abs(px) > 2.6)), 300 + j, 1, 0.5 + 0.5 * sin(6.2832 * (x * 0.5 + 2 * c)), 1
    up = (i + j) % 2
    t, side = 0, 0
    if abs(a) < 0.33:
        t = sqrt(1 - (a / 0.33) ** 2) * (0.3 + 0.12 * up)
    if abs(b) < 0.33:
        z = sqrt(1 - (b / 0.33) ** 2) * (0.42 - 0.12 * up)
        if z > t:
            t, side = z, 1
    return pal[side], t, 1 + i + 100 * side, side, 0.5, t > 0
w    = cloth()
fib  = mix(aniso_noise(scale=(400, 30), octaves=3, gain=0.8, seed=440), aniso_noise(scale=(30, 400), octaves=3, gain=0.8, seed=395), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=500)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=514)
r    = tile_random(w.id, seed=407).value
body = w.color * (0.6 + 0.3 * w.height + 0.2 * fib + 0.05 * w.twist + 0.06 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
body = mix("#6f9a86", body, w.open)
material(relief=0.005, tile_size=0.08, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
