# Five-bar tread plate, 24 cm across: groups of five short raised bars set crosswise, aluminium checker plate scuffed by boots
scuff = 0.5        # bright wear on the bars
@pixel(units=4, out="height id")
def form(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    if (i + j) % 2 > 0.5:
        a, b = b, a
    k = clamp(floor(b / 0.19 + 0.5), -2, 2)
    l = 0.4 - 0.045 * abs(k)
    e = 1 - hypot(max(abs(a) - l + 0.06, 0) / 0.06, (b - k * 0.19) / 0.062)
    return sqrt(max(1 - (1 - clamp(e, 0, 1)) ** 2, 0)), 1 + (k + 2) + 5 * (i % 4 + 4 * (j % 4))
m    = form()
r    = tile_random(m.id, seed=451).value
roll = aniso_noise(scale=(5, 260), octaves=3, gain=0.8, seed=458)
soft = fbm(freq=5, octaves=8, gain=0.68, seed=465)
scr  = scratches(count=500, length=(0.02, 0.2), width=0.0012, angle_spread=180, breakup=0.3, seed=472)
rub  = m.height.smoothstep(0.75, 1) * (soft + 0.3 * r - 0.62 + 0.5 * scuff).smoothstep(0, 0.2)
dirt = (soft - 0.2 * m.height - 0.45).smoothstep(0, 0.2)
material(relief=0.02, tile_size=0.24, base=surface(albedo=mix(mix(mix("#a3a7aa", "#c9cccd", 0.5 * roll + 0.4 * scr), "#eeefef", rub), "#8a8175", dirt * 0.55), metallic=1, roughness=0.3 + 0.12 * roll - 0.12 * rub + 0.2 * dirt, height=m.height - 0.05 * scr + 0.02 * roll))
