# Primer repair patches, 1.4 m across: an old blue panel half restored, red-oxide squares brushed over sanded spots, grey filler, feathered edges
rust = 0.35        # rust still coming through
@pixel(units=6, out="red_ grey_ sand_ dir_")
def form(x, y):
    a, b, s, q = 0, 0, 0, 0
    for k in range(11):
        cx, cy = 6 * fract(k * 0.618), 6 * fract(k * 0.29 + 0.1)
        dx, dy = x - cx, y - cy
        dx, dy = dx - 6 * round(dx / 6), dy - 6 * round(dy / 6)
        w, h = 0.45 + 0.7 * rnd(k, 3, 497), 0.35 + 0.6 * rnd(k, 4, 504)
        e = -box(dx, dy, w, h, 0.12)
        jag = 0.14 * noise(x, y, 1.4, 0.08, 511 + k) + 0.03 * noise(x, y, 0.2, 0.05, 518)
        s = max(s, smoothstep(e, -0.35, 0.1))
        if k % 3 < 2:
            a = max(a, smoothstep(e + jag, 0, 0.03))
        else:
            b = max(b, smoothstep(e + 0.05 * noise(x, y, 0.4, 0.4, 525), 0, 0.12))
    return a, b, s, q
m    = form()
soft = fbm(freq=5, octaves=9, gain=0.69, seed=532)
brush = aniso_noise(scale=(8, 190), octaves=3, gain=0.8, seed=539)
sand = scratches(count=1400, length=(0.03, 0.12), width=0.0015, angle_spread=180, curve=0.5, seed=546) * m.sand_
d    = fine_detail(size=0.02, specks=0.35, pits=0.25, seed=553)
red  = (soft - 0.78 + 0.3 * rust).smoothstep(0, 0.02) * (1 - m.red_)
blue = mix(mix("#4a7391", "#6c94ac", 0.5 * soft + 0.5 * d.tone), "#a9b9bf", max(sand, m.sand_ * 0.45))
prim = mix("#84392c", "#a55443", 0.6 * brush + 0.4 * d.tone)
fill = mix("#9a9d9b", "#b5b7b3", d.tone)
material(relief=0.003, tile_size=1.4, base=surface(albedo=mix(mix(mix(blue, fill, m.grey_), mix("#643823", "#a0603a", d.tone), red), prim, m.red_), metallic=0, roughness=mix(0.4 + 0.14 * d.tone + 0.3 * m.sand_, 0.7 + 0.1 * brush, max(m.red_, m.grey_)) + 0.1 * red + 0 * m.dir_, height=0.5 + 0.14 * m.red_ * (0.6 + 0.6 * brush) + 0.06 * m.grey_ - 0.05 * sand + 0.08 * d.height))
