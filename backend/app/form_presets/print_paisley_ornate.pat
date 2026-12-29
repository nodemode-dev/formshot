# Paisley print silk, 45 cm across: large curled drops filled with flowers, dots and scalloped rims in wine, teal, saffron and ivory
sheen = 0.35   # gloss of the silk
drape = 0.6   # depth of the soft folds
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def leaf(px, py, a, l, w):                   # pointed leaf from 0, 0 along angle a: above 0 inside; and the place across it
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    return 4 * w * u * (1 - u) - abs(v) - 0.3 * max(0, abs(u - 0.5) - 0.5), v
@helper
def bloom(px, py, r, n, deep, turn):         # flower outline with n petals
    return r * (1 - deep + deep * abs(cos(0.5 * n * (atan2(py, px) - turn))) ** 0.7) - hypot(px, py)
@helper
def drop(px, py, s):                         # paisley drop, tip up and bent over to the right: above 0 inside, and the way up
    t = clamp((0.62 * s - py) / (1.3 * s), 0, 1)
    d = 0.86 * s * sqrt(t) * (1 - t) ** 0.8 - abs(px - 0.52 * s * t * t * t * 1.3)
    if py < -0.68 * s:
        return -hypot(px - 0.676 * s, py + 0.68 * s) * 0.85, t
    return min(d, 0.62 * s - py) * 0.85, t
@pixel(units=2, out="color")
def drawn(x, y):
    c = "#5d1f2e"
    c = mix(c, "#7a2f3c", ink(0.022 - hypot(near(x, 0.125), near(y - 0.0625 * (round(x * 8) % 2), 0.125))))
    for k in range(4):
        sd = 1 - 2 * (k % 2)
        X, Y = 0.5 + (k % 2), 0.5 * (k % 2) + floor(k / 2)
        px, py = near(x - X, 2) * sd, near(y - Y - 0.5, 2)
        d, t = drop(px, py, 0.62)
        a = atan2(py - 0.1, px)
        c = mix(c, "#e9dcc0", ink(d + 0.055 + 0.018 * cos(26 * a)))
        c = mix(c, "#1f5a5e", ink(d + 0.035))
        c = mix(c, "#dba646", ink(d))
        c = mix(c, "#5d1f2e", ink(d - 0.022))
        c = mix(c, "#e9dcc0", ink(min(0.02 - abs(d - 0.052), 0.018 - abs(near(a, 0.2618)) * hypot(px, py - 0.1) * 0.8)))
        c = mix(c, "#1f5a5e", ink(d - 0.085))
        c = mix(c, "#dba646", ink(0.006 - abs(d - 0.095)))
        qx, qy = px, py - 0.12
        c = mix(c, "#e9dcc0", ink(bloom(qx, qy, 0.17, 8, 0.3, 0)))
        c = mix(c, "#b8433f", ink(bloom(qx, qy, 0.13, 8, 0.35, 0)))
        c = mix(c, "#dba646", ink(0.05 - hypot(qx, qy)))
        for V, W in ((-0.16, 0.05), (-0.29, 0.04), (-0.4, 0.028)):
            s = clamp((0.384 - py) / 0.806, 0, 1)
            c = mix(c, "#dba646", ink(bloom(px - 0.42 * s * s * s, py - V, W + 0.012, 6, 0.3, 0)))
            c = mix(c, "#b8433f", ink(bloom(px - 0.42 * s * s * s, py - V, W * 0.7, 6, 0.3, 0)))
        fx, fy = near(x - X - 0.5, 2), near(y - Y - 0.06, 2)
        for A in (0.6, 1.57, 2.54):
            e, v = leaf(fx, fy, A, 0.2, 0.03)
            c = mix(c, "#1f5a5e", ink(e))
            c = mix(c, "#dba646", ink(min(e, 0.004 - abs(v))))
        c = mix(c, "#e9dcc0", ink(bloom(fx, fy, 0.09, 5, 0.3, 0.3)))
        c = mix(c, "#dba646", ink(0.028 - hypot(fx, fy)))
    return c
p    = drawn()
fold = warp(fbm(freq=2, octaves=3, gain=0.42, seed=204), amount=0.09, freq=2, octaves=2, seed=205)
rib  = waves(shape="sine", freq=(64, 64))
yarn = aniso_noise(scale=(300, 40), octaves=3, gain=0.8, seed=206)
dust = fbm(freq=100, octaves=4, gain=0.95, seed=207)
material(relief=0.0225, tile_size=0.45, base=surface(albedo=p.color.blur(0.0006) * (0.78 + 0.2 * yarn + 0.14 * dust + 0.05 * rib), roughness=(0.62 - 0.4 * sheen + 0.12 * yarn + 0.1 * dust).clamp(0.12, 1), height=drape * fold + 0.008 * yarn + 0.004 * rib))
