# Pin-fin heat sink, 5 cm across: round aluminium pins standing in a square grid on a milled base, tips cut bright, dust settled below
dust = 0.4         # dust between the pins
@pixel(units=7, out="height id tip r")
def form(x, y):
    i, j = floor(x), floor(y)
    c = i + 7 * j
    a, b = x - i - 0.5, y - j - 0.5
    r = hypot(a, b)
    z = 0
    if r < 0.31:
        z = 0.92 + 0.05 * rnd(c, 1, 80) - 0.08 * smoothstep(r, 0.26, 0.31)
    return z, 1 + c, smoothstep(r, 0.29, 0.27), r
m    = form()
r    = tile_random(m.id, seed=87).value
turn = 0.5 + 0.5 * sin(m.r * 160)
mill = aniso_noise(scale=(6, 220), octaves=3, gain=0.8, seed=94)
soft = fbm(freq=7, octaves=8, gain=0.68, seed=101)
fluff = (1 - m.height.smoothstep(0, 0.2)) * (soft - 0.62 + 0.5 * dust).smoothstep(0, 0.12)
dirt = fluff.threshold(0.5)
material(relief=0.14, tile_size=0.05, base=surface(albedo=mix(mix(mix("#83878b", "#a9adb0", mill), mix("#c0c3c5", "#eeefef", 0.5 * r + 0.5 * turn), m.tip), mix("#6f675c", "#988f81", soft), dirt), metallic=1 - dirt, roughness=mix(mix(0.42 + 0.1 * mill, 0.14 + 0.14 * turn + 0.08 * r, m.tip), 0.95, dirt), height=m.height + 0.03 * dirt * soft))
