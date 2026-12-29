# Swallowtail caterpillar, 3 cm across: plump pale green folds, each with a black belt studded with orange dots
plump = 0.6        # fullness of the folds
@pixel(units=1, out="fold belt dot id")
def segs(x, y):
    v = y * 5 + 0.05 * noise(x, y, 0.3, 0.3, 2041)
    j = floor(v)
    b = v - j
    c = x * 5
    p = c - floor(c) - 0.5
    belt = smoothstep(abs(b - 0.52 + 0.04 * cos(6.2832 * c)), 0.2, 0.17)
    d = hypot(p * 1.0, (b - 0.52))
    dot = smoothstep(d, 0.15, 0.12)
    thin = smoothstep(abs(b - 0.93), 0.05, 0.03) * smoothstep(abs(p), 0.32, 0.28)
    gap = smoothstep(abs(p), 0.5, 0.47)
    sub = 0.12 * abs(sin(3.14159 * 3 * b))
    return sqrt(sin(3.14159 * b)) + sub, max(belt * gap, thin), dot, j % 5
s    = segs()
fine = fbm(freq=80, octaves=5, gain=0.8, seed=2051)
soft = fbm(freq=5, octaves=4, gain=0.5, seed=2052)
gran = worley(scale=70, bend=0.3, seed=2053)
skin = mix("#9cc46a", "#dbe8b0", 0.6 * soft + 0.3 * s.fold)
col  = mix(mix(skin, "#26252a", s.belt), "#f08a2a", s.dot) * (0.8 + 0.22 * (1 - gran.f1) + 0.1 * fine)
material(relief=0.1, tile_size=0.03, base=surface(albedo=col, roughness=0.42 + 0.14 * fine, height=(0.4 + 0.6 * plump) * 0.6 * s.fold + 0.05 * s.dot + 0.025 * (1 - gran.f1)))
