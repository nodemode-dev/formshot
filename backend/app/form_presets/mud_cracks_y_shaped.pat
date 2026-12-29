# First shrinkage cracks, 50 cm across: smooth drying mud opening in lone three-armed stars and bird-foot cracks that do not yet meet
@pixel(units=4, out="gap near")
def star(x, y):
    gap, near = 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 4, gy % 4
            dx = x - gx - 0.5 - 0.75 * (rnd(a, b, 113) - 0.5)
            dy = y - gy - 0.5 - 0.75 * (rnd(a, b, 114) - 0.5)
            q, w = rnd(a, b, 115), rnd(a, b, 116)
            t = 0.0 + 6.283 * (rnd(a, b, 117) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 4
            for m in range(3):
                ang = t + 2.0944 * m + 0.9 * (rnd(a + 7 * m, b, 119) - 0.5)
                L = (0.2 + 0.32 * rnd(a, b + 11 * m, 120)) * (0.6 + 0.5 * w)
                c, s = cos(ang), sin(ang)
                al = dx * c + dy * s
                ac = dy * c - dx * s + 0.22 * al * noise(x, y, 0.4, 0.4, 121) + 0.022 * noise(x, y, 0.08, 0.08, 122)
                if al > -0.02 and al < L:
                    near = max(near, smoothstep(abs(ac), 0.16, 0) * (1 - al / L))
                    gap = max(gap, smoothstep(abs(ac), max((0.05 + 0.03 * q) * (1.02 - al / L), 0.008), 0.003))
    return gap, near
s    = star()
dry  = 0.5         # how pale the drying rims are
slow = fbm(freq=4, octaves=5, gain=0.5, seed=123)
silt = aniso_noise(scale=(3, 30), octaves=4, gain=0.6, seed=124)
d    = fine_detail(size=0.02, specks=0.25, pits=0.3, seed=125)
pit  = scatter(count=260, size=0.005, scale=(0.3, 1), softness=0.7, seed=126)
wet  = slow.smoothstep(0.35, 0.65)
mud  = mix("#6e655a", "#8b8172", wet) * (0.65 + 0.6 * d.tone + 0.12 * silt)
mud  = mix(mud, "#b0a591", s.near * (0.3 + 0.6 * dry))
material(relief=0.03, tile_size=0.5, base=surface(albedo=mix(mud, "#2f2923", s.gap * 0.95), roughness=0.38 + 0.35 * wet + 0.2 * s.near, height=0.6 + 0.25 * slow + 0.1 * s.near - 0.65 * s.gap - 0.08 * pit.height + 0.04 * d.height))
