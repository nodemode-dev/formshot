# Ringed seal coat, 60 cm across: sleek grey hide with pale loops that touch and overlap, wet shine
wet = 0.6          # wet shine
@pixel(units=8, out="loop hole")
def loops(x, y):
    a, b = x + 0.1 * noise(x, y, 0.7, 0.7, 301), y + 0.1 * noise(x, y, 0.7, 0.7, 302)
    best, inn = 0, 0
    for g in range(9):
        i, j = floor(a) + g % 3 - 1, floor(b) + floor(g / 3) - 1
        u, v = i % 8, j % 8
        dx, dy = a - i - rnd(u, v, 303), (b - j - rnd(u, v, 304)) * (0.8 + 0.5 * rnd(u, v, 305))
        r = 0.24 + 0.2 * rnd(u, v, 306)
        d = hypot(dx, dy)
        best = max(best, smoothstep(abs(d - r), 0.085, 0.02) * (rnd(u, v, 307) > 0.15))
        inn = max(inn, smoothstep(d, r, r - 0.1))
    return best, inn
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=311) - 0.5, 0.35 * (fbm(freq=4, octaves=3, gain=0.5, seed=312) - 0.5))
hair = warp(aniso_noise(scale=(256, 26), octaves=3, gain=0.75, seed=313), by=flow, amount=0.04)
tuft = warp(aniso_noise(scale=(51, 17), octaves=3, gain=0.6, seed=314), by=flow, amount=0.04)

l    = loops()
mark = warp(l.loop, by=vec2(0.15 * (tuft - 0.5), hair - 0.5), amount=0.012)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=317)
grey = mix("#4b4e52", "#7d7f7f", soft) * (1 - 0.25 * l.hole)
col  = mix(grey, "#d3cfc4", mark * 0.85) * (0.75 + 0.45 * hair)
material(relief=0.006, tile_size=0.6, base=surface(albedo=col, roughness=(0.6 - 0.42 * wet + 0.2 * hair).clamp(0.08, 1), height=0.3 * hair + 0.2 * tuft + 0.4 * soft))
