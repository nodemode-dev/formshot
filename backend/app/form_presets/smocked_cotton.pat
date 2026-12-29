# Smocked cotton, 20 cm across: fabric gathered by honeycomb stitches into soft diamond pleats, rose thread knots
gather = 0.7       # depth of the pleats
@pixel(units=12, out="pleat knot")
def smock(x, y):
    v = y / 1.5
    s = 0.36 * (1 - 2 * smoothstep(abs((v - floor(v)) * 2 - 1), 0, 1))
    best = 9
    for k in range(3):
        i = floor(x) + k - 1
        sg = 1 - 2 * (abs(i) % 2)
        d = abs(x - i - 0.5 - sg * 0.5 * cos(6.2832 * v / 2) * 0.9)
        best = min(best, d)
    kn = 9
    for m in range(3):
        for n in range(3):
            i, j = floor(x / 2) + m - 1, floor(v) + n - 1
            c = 2 * i + 1 + (abs(j) % 2)
            kn = min(kn, hypot(x - c, (v - j) * 1.5))
    return smoothstep(best, 0.5, 0.0), smoothstep(kn, 0.13, 0.05)
p    = smock()
w    = weave(count=260, width=1.0, rough=0.4, fibres=6, hairs=0.1, seed=1)
crim = aniso_noise(scale=(80, 24), octaves=3, gain=0.6, seed=2)
soft = fbm(freq=6, octaves=5, gain=0.55, seed=3)
col  = mix("#9fb3c9", "#dbe5ee", 0.4 * w.tone + 0.35 * p.pleat + 0.25 * soft)
material(relief=0.045, tile_size=0.2, base=surface(albedo=mix(col, "#b8475a", p.knot), roughness=0.86, height=gather * p.pleat.pow(0.7) + 0.1 * crim * (1 - p.pleat) - 0.2 * p.knot.blur(0.01) + 0.18 * p.knot + 0.015 * w.height))
