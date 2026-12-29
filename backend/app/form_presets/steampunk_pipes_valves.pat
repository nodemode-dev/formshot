# Steampunk pipes, 1.6 m across: upright copper, brass and iron pipes side by side with flanged joints, red hand wheels, soot between them
@pixel(units=8, out="height id a kind w_")
def pipes(x, y):
    i = floor(x)
    f = x - i - 0.5
    w = 0.36 + 0.1 * rnd(i % 8, 1, 1091)
    z = 0.45 + 0.35 * floor(3 * rnd(i % 8, 2, 1091)) / 2
    a = f / w
    best, kd = 0.05, 0
    if abs(a) < 1:
        best, kd = z + 0.55 * w * sqrt(1 - a * a), 1
    for k in range(3):
        c = 8 * rnd(i % 8, 3 + k, 1092)
        d = y - c
        d -= 8 * round(d / 8)
        if abs(d) < 0.2 and abs(f) < 0.48:
            b = f / 0.48
            h2 = z + 0.6 * 0.48 * sqrt(1 - b * b) + 0.05 - 0.05 * smoothstep(abs(d), 0.035, 0.012)
            bt = d * 1.0
            q = asin(b) / 0.62
            h2 += 0.07 * smoothstep(hypot((q - floor(q) - 0.5) * 0.3, abs(d) - 0.115), 0.065, 0.045)
            if h2 > best:
                best, kd = h2, 2
    wh = 0
    for m in range(3):
        j = floor(x / 2) + m - 1
        jj = j % 4
        cx, cy = 2 * j + 1 + 0.5 * (2 * floor(2 * rnd(jj, 1, 1093)) - 1), 8 * rnd(jj, 2, 1093)
        px, py = x - cx, y - cy
        py -= 8 * round(py / 8)
        r, t = hypot(px, py), atan2(py, px) + rnd(jj, 3, 1093)
        g = 0.085 - abs(r - 0.62)
        s = t / 6.2832 * 5
        sp = 0.06 - abs(s - floor(s) - 0.5) * 6.2832 / 5 * r
        e = max(g, max(sp * (r < 0.6), 0.16 - r))
        if e > 0:
            best, kd, wh = 1.35 + sqrt(e) * 0.5, 3, 1
    return best, 1 + i % 8, a, kd, w
grime = 0.5        # soot and leaks
s    = pipes()
r    = tile_random(s.id, seed=1094).value
soft = fbm(freq=5, octaves=7, gain=0.62, seed=1095)
fine = fbm(freq=50, octaves=4, gain=0.8, seed=1096)
run  = aniso_noise(scale=(70, 4), octaves=5, gain=0.65, seed=1097)
met  = ramp(r, [(0, "#cf8a62"), (0.3, "#d2a656"), (0.55, "#9a9c9e"), (0.75, "#c07c58"), (0.9, "#c89c50")], interpolation="constant")
met  = mix(met, "#b6924e", (s.kind == 2) * 0.8)
red  = (s.kind == 3) * 1.0
dirt = max((run + 0.3 * soft - 0.86 + 0.25 * grime).smoothstep(0, 0.05), (0.32 - s.height).smoothstep(0, 0.1)).threshold(0.5) * (1 - red)
material(relief=0.11, tile_size=1.6, base=surface(albedo=mix(mix(met * (0.85 + 0.25 * fine), mix("#3a322c", "#57483a", fine), dirt), mix("#a02a22", "#c23a2c", soft), red), roughness=mix(mix(0.24 + 0.2 * fine, 0.85, dirt), 0.38, red), height=0.62 * s.height + 0.01 * fine, metallic=(1 - dirt) * (1 - red)))
