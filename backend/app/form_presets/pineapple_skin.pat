# Pineapple skin, 15 cm across: six-sided eyes in slanting rows, orange and green, every one with a dry bract and a hooked tip
ripe = 0.6         # from green to orange
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=5, out="h id ed bract eye")
def eyes(x, y):
    n1, n2, who, ax, ay = 9, 9, 0, 0, 0
    yy = y * 1.2
    for m in range(3):
        for n in range(3):
            j = floor(yy) + n - 1
            i = floor(x) + m - 1
            a, b = (i + 10) % 5, (j + 12) % 6
            dx, dy = x - i - 0.5 * ((j + 12) % 2) - 0.25 + 0.05 * (rnd(a, b, 5841) - 0.5), (yy - j - 0.5) / 1.2
            r = hypot(dx, dy * 1.04)
            if r < n1:
                n2, n1, who, ax, ay = n1, r, 1 + a + 5 * b, dx, dy
            elif r < n2:
                n2 = r
    ed = n2 - n1
    t = (ay + 0.36) / 0.62
    wd = 0.3 * (1 - t) ** 0.8 * min(1, 6 * t + 0.3) if t > 0 and t < 1 else 0
    br = smoothstep(wd - abs(ax) + 0.02 * noise(x, y, 0.1, 0.1, 5842), 0.0, 0.03)
    dome = smoothstep(ed, 0.0, 0.5)
    ey = smoothstep(hypot(ax, ay - 0.05), 0.16, 0.04)
    h = 0.55 * dome ** 0.6 - 0.12 * ey + br * (0.08 + 0.2 * smoothstep(t, 0.2, 1.0))
    return h, who, ed, br, ey
s    = eyes()
r    = tile_random(s.id, seed=5845).value
fib  = aniso_noise(scale=(150, 14), octaves=4, gain=0.72, seed=5846)
d    = fine_detail(id=s.id, size=0.03, specks=0.4, pits=0.2, cracks=0.3, seed=5847)
soft = fbm(freq=3, octaves=4, seed=5848)
body = mix(mix("#5f7a2f", "#8a9a3f", r), mix("#c2852a", "#dba445", r), (ripe * 1.3 - 0.35 + 0.7 * (soft - 0.3) + 0.35 * s.ed.smoothstep(0.1, 0.5) - 0.1).clamp())
body = mix(body, "#7a4a22", max(s.ed.smoothstep(0.1, 0.0) * 0.7, s.eye * 0.55))
husk = mix("#8f7a55", "#d0bd94", fib)
material(relief=0.07 * (0.5 + depth), tile_size=0.15, base=surface(albedo=mix(body, husk, s.bract * 0.9) * (0.62 + 0.7 * d.tone), roughness=mix(0.45, 0.78, s.bract), height=s.h + 0.05 * fib * s.bract + 0.02 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
