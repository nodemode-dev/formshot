# Ground beetle wing cases, 2 cm across: violet black shell with raised chains and rows of dimples down each side of the seam
glint = 0.6        # violet and green glint
@pixel(units=16, out="rib chain pit seam")
def cases(x, y):
    a = abs(x - 8)
    i = floor(a)
    f = a - i - 0.5
    kind = i % 4
    rib = exp(-((f / 0.24) ** 2)) * (kind != 3)
    v = y * 0.75 + rnd(i, x > 8, 1821)
    k = v - floor(v) - 0.5
    link = smoothstep(hypot(f * 0.95, k * 1.33 * 0.78), 0.36, 0.2) * (kind == 3)
    w = y * 1.5 + 0.5 * (i % 2)
    pit = smoothstep(hypot(abs(f) - 0.5, (w - floor(w) - 0.5) / 1.5), 0.19, 0.08)
    return rib, link, pit, smoothstep(a, 0.12, 0.03)
c    = cases()
soft = fbm(freq=3, octaves=4, gain=0.5, seed=1831)
fine = fbm(freq=70, octaves=5, gain=0.8, seed=1832)
h    = 0.35 * c.rib + 0.55 * c.chain - 0.3 * c.pit - 0.5 * c.seam
hue  = ramp(soft + 0.12 * (c.rib - 0.5), [(0.3, "#5a3a86"), (0.45, "#3f4a96"), (0.58, "#2f7a7a"), (0.7, "#7a5a3a")])
col  = mix("#26242a", hue, (0.25 + 0.7 * glint) * (0.35 + 0.5 * (c.rib + c.chain).clamp())) * (0.8 + 0.3 * fine)
material(relief=0.045, tile_size=0.02, base=surface(albedo=mix(col, "#1f1d21", c.pit * 0.6), roughness=0.2 + 0.16 * fine + 0.15 * c.pit, height=h + 0.03 * fine))
