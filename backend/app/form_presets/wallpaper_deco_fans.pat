# Art Deco fan wallpaper, 50 cm across: open fans with ribs and scalloped tops in staggered rows, gold foil lines on ink blue
aged = 0.3   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=4, out="color gold")
def drawn(x, y):
    c, g = "#1f2d44", 0
    for k in range(2):
        px, py = near(x - 0.5 * k, 1), near(y - 0.5 * k, 1) - 0.34
        r, a = hypot(px, py), atan2(px, -py)
        s = 1.05 / 3.5
        m = round(a / s)
        q = a - m * s
        top = 0.6 + 0.05 * cos(q / s * 3.1416)
        d = min(top - r, 1.05 + 0.001 - abs(a))
        d = min(d, 1)
        if abs(m) < 4:
            f = min(top - r, r - 0.08)
            c = mix(c, mix("#2f5d68", "#8fb3a6", smoothstep(r, 0.1, 0.65)), ink(f) * step(abs(a), 1.05))
            g = mix(g, 0, ink(f) * step(abs(a), 1.05))
            ln = max(0.007 - abs(top - r), max(0.005 - abs(top - r - 0.04), max(0.004 - r * abs(abs(q) - s / 2), 0.004 - abs(r - 0.3))))
            ln = max(ln, 0.003 - r * abs(q) - 0.2 * max(0, 0.32 - r))
            ln = max(ln, 0.02 - hypot(r - 0.46, r * q))
            g = max(g, ink(min(ln, min(r - 0.08, top + 0.008 - r))) * step(abs(a), 1.05 + 0.006 / max(r, 0.05)))
        g = max(g, ink(0.075 - r))
        g = max(g, ink(min(0.006 - abs(px), min(py - 0.05, 0.17 - py))))
    g = smoothstep(g, 0.35, 0.65)
    return c, g
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=529)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=530)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=531), amount=0.04, freq=4, seed=532)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=533).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
leaf_ = "#d9b566" * (0.82 + 0.2 * felt + 0.12 * gr)
material(relief=0.0025, tile_size=0.5, base=surface(albedo=mix(tint * (0.86 + 0.13 * gr + 0.12 * felt), leaf_, p.gold), roughness=mix((0.8 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), 0.3 + 0.2 * felt + 0.1 * hand, p.gold), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old, metallic=p.gold))
