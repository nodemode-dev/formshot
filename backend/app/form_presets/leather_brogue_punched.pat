# Brogue leather, 10 cm across: pinked edges and rows of large and small punched holes, overlapping wing panels, polished oxblood
polish = 0.7       # polish
@pixel(units=1, out="step_ hole edge stitch")
def wing(x, y):
    c = abs(x - 0.5)
    v = y * 2 + 1.5 * (0.5 - abs(0.5 - 2 * c)) * 0.55
    j = floor(v)
    b = (v - j) / 2
    n = 24
    u = x * n
    f = abs(u - floor(u) - 0.5)
    saw = b - 0.012 * (1 - 2 * f)
    top = smoothstep(saw, 0.0, 0.006)
    w = u * 0.5
    i = floor(w)
    g = (w - i - 0.5) * 2 / n
    big = smoothstep(hypot(g, b - 0.055), 0.0175, 0.0145)
    g2 = (w + 0.5 - floor(w + 0.5) - 0.5) * 2 / n
    sm = max(smoothstep(hypot(g2, b - 0.042), 0.0085, 0.006), smoothstep(hypot(g2, b - 0.068), 0.0085, 0.006))
    s = u * 1.5
    t = abs(s - floor(s) - 0.5)
    st = max(smoothstep(abs(b - 0.025), 0.003, 0.0012), smoothstep(abs(b - 0.088), 0.003, 0.0012)) * smoothstep(t, 0.36, 0.28)
    return top * (1 - 0.8 * smoothstep(b, 0.2, 0.5)), max(big, sm), smoothstep(saw, -0.02, 0.0) * (1 - top) + smoothstep(b, 0.49, 0.5), st
s    = wing()
gr   = worley(scale=130, bend=0.6, seed=2851).border.smoothstep(0, 0.16)
soft = fbm(freq=4, octaves=7, gain=0.6, seed=2852)
fine = fbm(freq=110, octaves=4, gain=0.85, seed=2853)
crease = fractures(mode="network", scale=10, width=0.0016, wiggle=0.6, branches=0.6, rough=0.3, seed=2855).depth
hide = mix("#5a1c1a", "#93352c", 0.5 * soft + 0.25 * gr + 0.2 * s.step_) * (0.88 + 0.2 * fine)
hide = mix(hide, "#34100f", max(0.8 * s.edge.clamp(), 0.35 * crease))
col  = mix(mix(hide, "#201314", s.hole), "#c98f70", s.stitch * 0.85)
material(relief=0.03, tile_size=0.1, base=surface(albedo=col, roughness=(0.5 - 0.36 * polish + 0.1 * fine + 0.4 * s.hole).clamp(0.08, 1), height=0.55 * s.step_ - 0.45 * s.hole + 0.02 * gr + 0.06 * soft + 0.08 * s.stitch - 0.04 * crease))
