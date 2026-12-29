# Radiator core, 12 cm across: folded aluminium fins between flat tubes, bent patches, bugs and dust
bent = 0.4         # bent fins
@pixel(units=6, out="tube fin louver")
def core(x, y):
    r = y - floor(y)
    if r < 0.2:
        return 0.75 + 0.2 * sqrt(max(1 - ((r - 0.1) / 0.1) ** 2, 0)), 0, 0
    t = (r - 0.2) / 0.8
    k = floor(y) % 6
    push = bent * smoothstep(noise(x, y, 0.9, 0.9, 3), 0.15, 0.6) * 0.09 * sin(3.1416 * t)
    v = (x + push) * 9 + 0.5 * (k % 2) + 0.35 * (abs(t - 0.5) * 2 - 0.5)
    f = abs(v - floor(v) - 0.5) * 2
    l = abs(t * 7 - floor(t * 7) - 0.5) * 2
    return 0, smoothstep(f, 0.55, 0.85), smoothstep(l, 0.75, 0.9)
c    = core()
soft = fbm(freq=6, octaves=8, gain=0.68, seed=1)
fine = aniso_noise(scale=(200, 40), octaves=3, gain=0.7, seed=2)
h    = max(c.tube, 0.7 * c.fin * (1 - 0.25 * c.louver))
dust = soft.smoothstep(0.5, 0.75) * 0.8
dirt = max(dust.threshold(0.55), 1 - h.smoothstep(0.05, 0.2).threshold(0.5))
col  = mix(mix("#b0b4b6", "#d6d9da", fine), mix("#3b3630", "#8d8271", h), dirt)
material(relief=0.045, tile_size=0.12, base=surface(albedo=col, metallic=1 - dirt, roughness=0.32 + 0.12 * fine + 0.4 * dirt, height=h))
