# Brocatelle, 60 cm across: puffed satin pomegranates in pointed frames standing out of a flat ribbed ground, old gold on faded green
puff = 0.65        # height of the satin figure
@pixel(units=2, out="fig vein")
def pom(x, y):
    f, v = 0, 0
    for k in range(2):
        px, py = x - 0.5 - k, y - 0.5 - k
        px, py = px - 2 * round(px / 2), py - 2 * round(py / 2)
        ax = abs(px)
        w_ = 0.5 * (0.5 + 0.5 * cos(3.1416 * min(abs(py) / 0.95, 1))) ** 0.75
        d = w_ - ax
        lobes = 0.018 * cos(26 * py)
        f = max(f, d > 0.0 + lobes and d < 0.085 + lobes)
        r, a = hypot(ax, py - 0.05), atan2(py - 0.05, ax)
        body_ = 0.2 - 0.02 * cos(6 * a) - hypot(ax * 1.05, (py - 0.05) * 0.8)
        f = max(f, body_ > 0)
        if body_ > 0.03:
            s, t = (ax + py * 0.8) * 11, (ax - py * 0.8) * 11
            v = max(v, smoothstep(min(abs(s - floor(s) - 0.5), abs(t - floor(t) - 0.5)), 0.12, 0.05))
        cr = abs(ax - 0.07 * (1 + 0 * k)) < 0.028 and py < -0.17 and py > -0.36 or ax < 0.018 and py < -0.17 and py > -0.42
        f = max(f, cr)
        for m in range(3):
            n = 0.55 + 0.62 * m
            cx, cy = 0.27 * cos(n - 0.3), 0.34 * sin(n - 0.3) + 0.08
            u, z = (ax - cx) * cos(n) + (py - cy) * sin(n), (py - cy) * cos(n) - (ax - cx) * sin(n)
            le = 0.045 * (1 - (u / 0.1) ** 2) - abs(z)
            if abs(u) < 0.1 and d > 0.11:
                f = max(f, le > 0)
                v = max(v, smoothstep(abs(z), 0.008, 0.003) * (le > 0))
    return f, v
p    = pom()
on   = p.fig * (1 - p.vein)
puffy = on.blur(0.006)
rib  = waves(shape="sine", freq=(0, 64))
sat  = aniso_noise(scale=(480, 30), octaves=3, gain=0.8, seed=353)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=384)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=279)
gold = mix("#a57c36", "#e3c27c", 0.6 * sat + 0.4 * puffy)
green = mix("#4c5f4c", "#7a8d74", 0.5 * rib + 0.3 * fine + 0.2 * soft)
material(relief=0.009, tile_size=0.6, base=surface(albedo=mix(green, gold, on.blur(0.0008)) * (0.92 + 0.14 * soft), roughness=mix(0.8, 0.32 + 0.14 * sat, on), height=0.12 * rib * (1 - on) + puff * (0.6 * puffy + 0.35 * on) + 0.04 * fine + 0.12 * soft))
