# Needle-felted meadow, 40 cm across: picture of combed wool, soft hills in greens under a pale sky with felted poppies and white clouds
combed = 0.6       # how far the wool strands show
green = ["#8fae8c", "#7d9f62", "#a7b45c", "#5f8a4c", "#4a7040"]
@pixel(units=40, out="color height")
def hills(x, y):
    c, z = mix("#a9c6d6", "#dfe6df", smoothstep(y, 0, 15)), 0.3
    s = noise(x, y, 9, 3.4, 381) + 0.5 * noise(x, y, 4, 2, 382)
    if s > 0.3 and y < 12 and y > 1:
        c, z = "#eceae2", 0.3 + 0.3 * smoothstep(s, 0.3, 0.7)
    for n in range(5):
        top = 12 + 5.2 * n + (2.4 - 0.2 * n) * sin(6.2832 * x / 40 * (1 + n % 2) + 2.1 * n) + 0.8 * noise(x, y, 6, 6, 383 + n)
        if y > top:
            c, z = green[n], 0.35 + 0.1 * n + 0.18 * smoothstep(y - top, 0, 1.6)
    if y > 37:
        c, z = mix(c, "#a9c6d6", smoothstep(y, 37, 39.8)), mix(z, 0.3, smoothstep(y, 37, 39.8))
    for m in range(2):
        for n in range(2):
            i, j = floor(x / 4) + m, floor(y / 3) + n
            u, v = i % 10, j % 13
            if v > 8 and v < 13 and rnd(u, v, 389) < 0.55:
                d = hypot(x - 4 * i - 1.6 * (rnd(u, v, 390) - 0.5), y - 3 * j - 1.4 * (rnd(u, v, 391) - 0.5)) / (0.4 + 0.12 * (v - 8))
                if d < 1:
                    c, z = "#c9402f" if d > 0.35 else "#3a2a2c", 0.8 + 0.25 * sqrt(1 - d * d)
    return c, z
p    = hills()
s1   = warp(aniso_noise(scale=(14, 120), octaves=5, gain=0.8, seed=392), amount=0.03, freq=5, octaves=3, seed=393)
mat_ = fbm(freq=30, octaves=6, gain=0.8, seed=394)
fuzz = fbm(freq=170, octaves=4, gain=1.0, seed=395)
h1   = scratches(count=2200, length=(0.02, 0.09), width=0.0008, angle_spread=180, curve=1.0, seed=396)
h2   = scratches(count=1800, length=(0.02, 0.1), width=0.0008, angle_spread=180, curve=1.0, seed=397)
wool = p.color * (0.62 + 0.35 * s1 * combed + 0.3 * fuzz + 0.12 * mat_)
material(relief=0.018, tile_size=0.4, base=surface(albedo=mix(mix(wool, "#e6e4d8", h1 * 0.3), p.color * 0.6, h2 * 0.3), roughness=0.95, height=0.75 * p.height + 0.14 * s1 * combed + 0.06 * fuzz + 0.05 * h1))
