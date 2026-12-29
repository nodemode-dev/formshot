# Pressed glass, daisy and button, 15 cm across: old moulded glass in canary yellow with raised daisies, faceted buttons and stippled ground
stipple = 0.5      # stippling between the flowers
depth = 0.5        # depth of the relief
@pixel(units=1, out="height id a b t s")
def press(x, y):
    q = 84
    ys = y * 4
    j = floor(ys)
    xs = x * 4
    i = floor(xs)
    u, v = i % 4, j % 4
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t, s = 0, 0
    d, an = hypot(a, b), atan2(b, a)
    pt = abs(cos(an * 6))
    e = (0.2 + 0.24 * pt ** 0.6) - d
    if d < 0.115:
        k = max(abs(a), abs(b))
        k = max(k, 0.7071 * (abs(a) + abs(b)))
        h = 0.35 + 0.45 * smoothstep(k, 0.105, 0.07)
    elif e > 0:
        h = 0.32 + 0.4 * smoothstep(e, 0, 0.06) * (0.55 + 0.45 * pt) * smoothstep(d, 0.115, 0.17) - 0.06 * smoothstep(pt, 0.94, 1)
        t = 1
    c = hypot(0.5 - abs(a), 0.5 - abs(b))
    if c < 0.17:
        k = max(max(0.5 - abs(a), 0.5 - abs(b)), 0.7071 * (1 - abs(a) - abs(b)))
        h = 0.35 + 0.5 * smoothstep(k, 0.15, 0.09)
        t = 2
    s = 1 if h <= 0 else 0
    if h <= 0:
        h = 0.2
    return h, (1 + u + 4 * v) * (h > 0), a, b, t, s
p    = press()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=95)
st   = scatter(count=9000, size=0.0042, scale=(0.7, 1), evenness=0.7, softness=1, seed=102)
material(relief=0.02, tile_size=0.15, base=surface(albedo=mix(mix("#b9a81f", "#e6da6a", 0.7 * p.height + 0.3 * soft), "#f0ecb0", p.height.smoothstep(0.55, 0.9) * 0.6) * (1 - 0.12 * p.s * st.height),
    roughness=0.05 + 0.05 * soft + 0.15 * p.s, height=(p.height + 0.14 * stipple * st.height * p.s) * (0.4 + 1.2 * depth)))
