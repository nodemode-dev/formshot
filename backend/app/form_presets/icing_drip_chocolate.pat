# Drip cake, 30 cm across: glossy chocolate running in drops of different length down smooth pale buttercream
runny = 0.5        # how far the drips run
depth = 0.5        # depth of the relief
@pixel(units=8, out="cover high")
def drip(x, y):
    y2 = (y + 1.6) % 8
    s = floor(y2 / 4)
    yy = y2 - 4 * s
    c, hh = 0, 0
    top = 0.95 + 0.1 * noise(x, y, 1.2, 9, 855)
    d0 = top - yy
    for k in range(5):
        i = floor(x) + k - 2
        cx = i + 0.5 + 0.35 * (rnd(i % 8, s, 862) - 0.5)
        ln = 1.1 + (0.5 + 1.7 * runny) * rnd(i % 8, s, 871 )
        w = 0.24 + 0.14 * rnd(i % 8, s, 879)
        dx = x - cx
        nk = w * (0.72 + 0.28 * smoothstep(yy, ln - 0.9, ln)) + 0.3 * smoothstep(yy, top + 0.35, top - 0.1) ** 2
        e = nk - abs(dx)
        if yy > ln:
            e = w - hypot(dx, yy - ln)
        d0 = max(d0, e)
        hh = max(hh, smoothstep(hypot(dx, (yy - ln) * 0.8), w * 1.2, 0))
    d0 = min(d0, yy - 0.07 + 0.05 * noise(x, y, 0.8, 8, 890))
    return smoothstep(d0, 0, 0.03), sqrt(clamp(d0 / 0.24, 0, 1)) * (0.75 + 0.35 * hh)
p    = drip()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=897)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=906)
comb = aniso_noise(scale=(5, 170), octaves=3, gain=0.7, seed=914)
cream = mix("#e3b9b6", "#f0d6cf", 0.45 * comb + 0.4 * soft + 0.15 * fine)
choc = mix("#2f1a11", "#55301d", 0.6 * soft + 0.4 * p.high)
material(relief=0.02, tile_size=0.3, base=surface(albedo=mix(cream * (1 - 0.25 * p.cover.blur(0.012)), choc, p.cover),
    roughness=mix(0.5 + 0.1 * comb, 0.08 + 0.08 * soft, p.cover), height=(0.25 + 0.05 * comb + 0.6 * p.high * p.cover + 0.05 * soft) * (0.4 + 1.2 * depth)))
