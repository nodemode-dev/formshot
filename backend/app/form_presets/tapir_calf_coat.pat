# Tapir calf coat, 35 cm across: rows of cream dashes and dots on dark brown, like a striped melon
marks = 0.85       # strength of the markings
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=421) - 0.5, 0.35 * (fbm(freq=4, octaves=3, gain=0.5, seed=422) - 0.5))
hair = warp(aniso_noise(scale=(220, 18), octaves=3, gain=0.75, seed=423), by=flow, amount=0.05)
tuft = warp(aniso_noise(scale=(44, 12), octaves=3, gain=0.6, seed=424), by=flow, amount=0.05)

@pixel(units=9, out="mark")
def dashes(x, y):
    a = x + 0.35 * noise(x, y, 3, 3, 425)
    i = floor(a)
    c = a - i - 0.5
    u = i % 9
    long = u % 2
    n = 6 + 12 * long
    n = 9 - 3 * (1 - long) + 9 * (long > 0.5) * (u % 4 > 2)
    v = y / 9 * n + 0.7 * rnd(u, 1, 426)
    j = floor(v)
    f = (v - j - 0.5) * 9 / n
    half = (0.5 * 9 / n) * (0.45 + 0.35 * rnd(u, j % n, 427))
    w = 0.17 + 0.07 * rnd(u, j % n, 428)
    e = hypot(c, max(abs(f) - half + w, 0)) + 0.05 * noise(x, y, 0.2, 0.2, 429)
    return smoothstep(e, w + 0.03, w - 0.04)
mark = warp(dashes(), by=vec2(0.15 * (tuft - 0.5), hair - 0.5), amount=0.02)
soft = fbm(freq=3, octaves=5, gain=0.55, seed=430)
col  = mix(mix("#4a3021", "#7d5638", 0.5 * tuft + 0.4 * soft), "#eadab6", mark * marks) * (0.6 + 0.75 * hair)
material(relief=0.012, tile_size=0.35, base=surface(albedo=col, roughness=0.8, height=0.55 * hair + 0.4 * tuft))
