# Seaweed marquetry, 50 cm across: dense curling fronds of holly let into walnut, mirrored left and right like a William and Mary table
polish= 0.6  # French polish
aged  = 0.35  # yellowed with age
@pixel(units=4, out="d")
def fronds(x, y):
    x = 2 - abs(x - 2)
    best = 9
    for m in range(-1, 2):
        for n in range(-1, 2):
            i, j = floor(x) + m, floor(y) + n
            s = 1 - 2 * ((i + j) % 2)
            dx, dy = x - i - 0.5, y - j - 0.5
            r = hypot(dx, dy)
            a = atan2(dy, dx) / 6.28319 * s + 0.25 * rnd(i % 4, j % 4, 31)
            if r < 0.72:
                t_ = log(max(r, 0.01) / 0.62) / 0.62 + a
                f = t_ - round(t_)
                w = 0.05 + 0.1 * abs(sin(a * 6.28319 * 7 + 9 * f)) * smoothstep(r, 0.02, 0.2) * (1 - smoothstep(r, 0.5, 0.7))
                best = min(best, (abs(f) - w) * r * 0.62)
    return best
d    = fronds().d + 0.006 * fbm(freq=30, octaves=3, seed=6751) - 0.003
leaf = d.smoothstep(0.004, -0.004)
glue = (d.abs() * -1 + 0.012).smoothstep(0, 0.01)
g1   = aniso_noise(scale=(5, 260), octaves=4, gain=0.7, seed=5713)
g2   = aniso_noise(scale=(200, 7), octaves=4, gain=0.7, seed=3635)
dark = ramp(g1, [(0.2, "#38241a"), (0.8, "#70503a")])
pale = mix(ramp(g2, [(0.2, "#d8cbab"), (0.8, "#ebe3cd")]), "#c8a366", aged * 0.7)
material(relief=0.0003, tile_size=0.5, base=surface(albedo=mix(mix(dark, pale, leaf), "#2a1a11", glue * 0.6), roughness=0.4 - 0.3 * polish + 0.05 * g1, height=0.5 + 0.04 * g1 - 0.05 * glue))
