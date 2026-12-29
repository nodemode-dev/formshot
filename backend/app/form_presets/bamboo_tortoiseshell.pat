# Tortoiseshell bamboo, 40 cm across: swollen culms whose nodes run zigzag so the joints bulge in turn like the plates of a shell, glossy olive

gold = 0.4         # yellow in the green
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=6, out="h id node across")
def culm(x, y):
    i = floor(x)
    a = (i + 6) % 6
    c = 2 * (x - i) - 1
    s = 1 if rnd(a, 0, 701) < 0.5 else -1
    q = (y + 6 * rnd(a, 1, 702)) / 1.5
    j = floor(q)
    k = 0.32 * c * s
    up = 1 if (floor(q + 0.0) % 2) < 1 else -1
    n0 = q - round(q)
    turn = 1 if (round(q) % 2) < 1 else -1
    node = q - round(q) - 0.30 * c * turn
    cell = q - 0.30 * c * turn
    d = abs(node)
    bulge = 0.5 + 0.5 * cos(6.2832 * node)
    w = 0.88 + 0.06 * noise(x, y, 2, 1.5, 703)
    r = sqrt(max(1 - (c / w) ** 2, 0))
    swell = (1 - bulge) ** 0.6
    if abs(c) > w:
        return 0, 0, 0, 0
    return 0.15 + r * (0.55 + 0.3 * swell) + 0.09 * smoothstep(d, 0.05, 0.015) - 0.05 * smoothstep(abs(node - 0.055), 0.03, 0.005), 1 + a + 6 * ((floor(cell) + 40) % 4), smoothstep(d, 0.09, 0.02), c
b    = culm()
r    = tile_random(b.id, seed=704).value
fib  = aniso_noise(scale=(220, 5), octaves=4, gain=0.7, seed=705)
d    = fine_detail(size=0.03, specks=0.3, pits=0.1, cracks=0.05, seed=706)
soft = fbm(freq=5, octaves=5, seed=707)
skin = mix(mix("#5d6f2c", "#8b9a43", 0.5 * r + 0.5 * soft), mix("#b59b45", "#d3bd69", d.tint), (soft + 0.5 * r - 0.9 + 0.7 * gold).smoothstep(0, 0.35)) * (0.72 + 0.25 * fib + 0.3 * d.tone)
skin = mix(skin, "#e4e0c6", b.node * 0.35)
on   = b.h.smoothstep(0.05, 0.2)
material(relief=0.075 * (0.5 + depth), tile_size=0.4, base=surface(albedo=mix("#23251a", skin, on), roughness=mix(0.9, 0.26 + 0.2 * d.tone, on), height=b.h + 0.008 * fib), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
