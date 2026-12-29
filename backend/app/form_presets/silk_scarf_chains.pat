# Silk scarf, gold chains, 50 cm across: crossing gold chains with ring medallions on navy and ivory, coral cord between, equestrian scarf style
sheen = 0.6   # gloss of the silk
drape = 0.7   # depth of the soft folds
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def bloom(px, py, r, n, deep, turn):         # flower outline with n petals
    return r * (1 - deep + deep * abs(cos(0.5 * n * (atan2(py, px) - turn))) ** 0.7) - hypot(px, py)
@helper
def oval(px, py, a, l, w):                   # ellipse round 0, 0, half length l, half width w
    u, v = px * cos(a) + py * sin(a), py * cos(a) - px * sin(a)
    return (1 - hypot(u / l, v / w)) * min(l, w)
@pixel(units=2, out="color")
def drawn(x, y):
    a, b = x + y, x - y
    i, j = floor(a), floor(b)
    c = "#e8dfca"
    if (i + j) % 2 == 0:
        c = "#22304f"
    u, v = near(a - 0.5, 1) * 0.7071, near(b - 0.5, 1) * 0.7071
    c = mix(c, "#c9543f", ink(0.012 - abs(abs(u) + abs(v) - 0.42) * 0.7))
    for k in range(2):
        s, t = a * 0.7071, near(b, 1) * 0.7071
        if k == 1:
            s, t = b * 0.7071, near(a, 1) * 0.7071
        q = 0.7071 / 5
        m = near(s, q)
        n = near(s - q / 2, q)
        d = 0.016 - abs(oval(m, t, 0, 0.056, 0.036) - 0.006)
        c = mix(c, "#6b4a1f", ink(d + 0.006 - 9 * step(0.068, abs(m)) ))
        c = mix(c, "#d9ab4a", ink(d - 9 * step(0.068, abs(m))))
        c = mix(c, "#f2dc94", ink(min(d - 0.006, -t * 1.0 - 0.0) - 9 * step(0.068, abs(m))))
        d = min(0.042 - abs(n), 0.011 - abs(t))
        c = mix(c, "#6b4a1f", ink(d + 0.005))
        c = mix(c, "#ecc970", ink(d))
    px, py = near(a, 1) * 0.7071, near(b, 1) * 0.7071
    r = hypot(px, py)
    c = mix(c, "#6b4a1f", ink(0.032 - abs(r - 0.1)))
    c = mix(c, "#d9ab4a", ink(0.025 - abs(r - 0.1)))
    c = mix(c, "#f2dc94", ink(0.007 - abs(r - 0.108)))
    c = mix(c, "#c9543f", ink(0.062 - r))
    c = mix(c, "#f2dc94", ink(bloom(px, py, 0.05, 8, 0.4, 0)))
    return c
p    = drawn()
fold = warp(fbm(freq=2, octaves=3, gain=0.42, seed=315), amount=0.09, freq=2, octaves=2, seed=316)
rib  = waves(shape="sine", freq=(64, 64))
yarn = aniso_noise(scale=(300, 40), octaves=3, gain=0.8, seed=317)
dust = fbm(freq=100, octaves=4, gain=0.95, seed=318)
material(relief=0.025, tile_size=0.5, base=surface(albedo=p.color.blur(0.0006) * (0.78 + 0.2 * yarn + 0.14 * dust + 0.05 * rib), roughness=(0.62 - 0.4 * sheen + 0.12 * yarn + 0.1 * dust).clamp(0.12, 1), height=drape * fold + 0.008 * yarn + 0.004 * rib))
