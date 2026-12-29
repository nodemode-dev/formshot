# Glacier crevasses, 80 m across: parallel gaping cracks bending across a snowy glacier, deep blue walls, sagging snow bridges
@pixel(units=5, out="h sag wall")
def rift(x, y):
    h, sag, wall = 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 5, gy % 5
            dx = x - gx - 0.5 - 0.55 * (rnd(a, b, 114) - 0.5)
            dy = y - gy - 0.5 - 0.55 * (rnd(a, b, 115) - 0.5)
            q, w = rnd(a, b, 116), rnd(a, b, 117)
            t = 0.0 + 6.283 * (rnd(a, b, 118) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 5
            L = 0.55 + 0.42 * q
            U = dx
            V = dy + 0.34 * dx * dx + 0.1 * noise(x, y, 0.8, 0.8, 111) + 0.02 * noise(x, y, 0.12, 0.12, 112)
            wd = (0.05 + 0.1 * w) * sqrt(max(0, 1 - (U / L) ** 2))
            if abs(U) < L:
                z = smoothstep(abs(V), wd, wd * 0.72)
                br = smoothstep(noise(x, y, 0.35, 1, 113), 0.35, 0.5)
                h = max(h, z * (1 - 0.7 * br))
                sag = max(sag, smoothstep(abs(V), wd * 2.4, wd))
                wall = max(wall, z * smoothstep(V, 0, -wd))
    return h, sag, wall
deep = 0.6         # how dark the gaps are
c    = rift()
soft = fbm(freq=4, octaves=6, gain=0.58, seed=121)
grit = fbm(freq=100, octaves=5, gain=0.95, seed=122)
lay  = aniso_noise(scale=(6, 120), octaves=3, gain=0.6, seed=123)
drift = warp(waves(shape="sine", freq=(9, 23)), amount=0.05, freq=4, octaves=3, seed=124)
snow = mix("#dfe7ec", "#f0f0ee", 0.5 * grit + 0.3 * drift + 0.2) * (0.92 + 0.12 * soft)
blue = mix(mix("#7fb4d2", "#b9d8e6", lay), mix("#24506f", "#3a7597", lay), deep * (1 - c.wall * 0.7))
h    = 0.7 + 0.25 * soft + 0.03 * drift - 0.08 * c.sag - 0.8 * c.h
material(relief=0.065, tile_size=80, base=surface(albedo=mix(mix(snow, "#b7cddb", c.sag * 0.3), blue, c.h), roughness=mix(0.75, 0.3, c.h), height=h + 0.012 * grit))
