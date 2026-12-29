# Patchwork madras, 60 cm across: squares cut from many different bright checks and sewn together, some turned, summer cotton
fluff = 0.25       # soft fibres over the threads
pal = ["#d9493f", "#f0a63a", "#2f6fa3", "#efe6d2", "#3f8a68", "#e58aa0", "#26365c", "#f3d56b", "#7fb7c4"]
@pixel(units=128, out="color height id side twist open")
def cloth(x, y):
    n, m = floor(x / 32), floor(y / 32)
    me = n + 5 * m
    s = 4 + 2 * floor(3 * rnd(n, m, 61))
    u, v = x, y
    if rnd(n, m, 62) > 0.5:
        u, v = y, x
    i, j = floor(u), floor(v)
    a, b = u - i - 0.5, v - j - 0.5
    up = (i + j) % 2
    k, c = floor((i % 32) / s), a
    if up == 0:
        k, c = floor((j % 32) / s), b
        k = k + 20 * (rnd(n, m, 63) > 0.6)
    q = floor(rnd(k, me, 64) * 9)
    thin = ((i * up + j * (1 - up)) % 32 % s < 2 and rnd(k, me, 65) > 0.5)
    if thin:
        q = 3 + 3 * (rnd(k, me, 66) > 0.5)
    e = min(16 - abs(x - 32 * n - 16), 16 - abs(y - 32 * m - 16))
    t = sqrt(max(1 - (c / 0.54) ** 2, 0)) * 0.35 + 0.65 * smoothstep(e, 0, 1.6)
    return pal[q] * (0.75 + 0.25 * smoothstep(e, 0, 1)), t, 1 + 200 * me + i * up + 60 * (1 - up) + j * (1 - up), 1 - up, 0.5, 1
w    = cloth()
fib  = mix(aniso_noise(scale=(640, 30), octaves=3, gain=0.8, seed=860), aniso_noise(scale=(30, 640), octaves=3, gain=0.8, seed=668), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=425)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=395)
r    = tile_random(w.id, seed=502).value
puck = fbm(freq=22, octaves=4, gain=0.55, seed=431)
body = w.color * (0.62 + 0.2 * w.height + 0.2 * fib + 0.04 * w.twist + 0.1 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.004, tile_size=0.6, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=0.7 * w.height + 0.22 * puck + 0.4 * fluff * fuzz))
