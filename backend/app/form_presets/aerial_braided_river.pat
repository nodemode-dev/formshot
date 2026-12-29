# Braided river, 800 m across: milky glacier water split into dozens of crossing threads over a wide grey gravel bed
flood = 0.5        # how much water comes down
@pixel(units=4, out="w old shoal")
def threads(x, y):
    X = x + 0.1 * fbm(x, y, 0.7, 0.7, 21, 4)
    Y = y + 0.1 * fbm(x, y, 0.7, 0.7, 22, 4)
    w, old, sh = 0, 0, 0
    for k in range(9):
        A = 0.18 + 0.3 * rnd(k, 1, 23)
        n = 1 + floor(2.99 * rnd(k, 2, 23))
        c = 4 * (k + 0.5) / 9 + A * sin(1.5708 * n * X + 6.28 * rnd(k, 3, 23)) + 0.5 * A * sin(1.5708 * (n + 2) * X + 6.28 * rnd(k, 4, 23)) + 0.12 * noise(X, k + 0.5, 0.5, 0.5, 24)
        d = Y - c
        d -= 4 * round(d / 4)
        g = 0.05 * (0.25 + rnd(k, 5, 23)) * (0.8 + 0.7 * noise(X, k + 0.2, 0.6, 0.6, 25))
        z = smoothstep(abs(d), g * 1.15, g * 0.8)
        if k % 3 == 2:
            old = max(old, z)
        else:
            w = max(w, z)
        sh = max(sh, smoothstep(abs(d), g * 3.5, g))
    return w, old, sh
t    = threads()
bars = warp(aniso_noise(scale=(7, 26), octaves=5, gain=0.6, seed=26), amount=0.05, freq=4, octaves=4, seed=27)
d    = fine_detail(size=0.012, specks=0.5, pits=0.3, seed=28)
soft = fbm(freq=5, octaves=8, gain=0.66, seed=29)
veg  = (soft - 0.6).smoothstep(0, 0.05) * (1 - t.shoal)
wat  = max(t.w, t.old * (soft - 0.62 + 0.4 * flood).smoothstep(0, 0.05))
gra  = ramp(bars, [(0.25, "#7d7c77"), (0.5, "#9a9890"), (0.75, "#b9b5a8")]) * (0.55 + 0.9 * d.tone)
gra  = mix(gra, "#77756c", t.shoal * 0.35 + t.old * 0.3)
gra  = mix(gra, mix("#6a7048", "#8d8a58", d.tint), veg * 0.75)
blu  = ramp(0.6 * t.w + 0.4 * soft, [(0.2, "#8fb3ae"), (0.55, "#6a9ea3"), (0.85, "#4b8391")])
material(relief=0.006, tile_size=800, base=surface(albedo=mix(gra, blu, wat), roughness=mix(0.92, 0.1, wat), height=0.5 + 0.3 * bars + 0.05 * d.height - 0.2 * t.shoal - 0.25 * wat))
