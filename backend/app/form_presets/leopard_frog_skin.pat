# Leopard frog skin, 6 cm across: bright green back, brown ovals ringed in pale lime, two long raised folds, dewy
wet = 0.7          # wet shine
@pixel(units=6, out="spot halo")
def ovals(x, y):
    s, h1 = 0, 0
    for g in range(9):
        i, j = floor(x) + g % 3 - 1, floor(y) + floor(g / 3) - 1
        u, v = i % 6, j % 6
        dx, dy = x - i - 0.5 - 0.4 * (rnd(u, v, 1651) - 0.5), y - j - 0.5 * (i % 2) - 0.25 - 0.4 * (rnd(u, v, 1652) - 0.5)
        th = 0.6 * (rnd(u, v, 1653) - 0.5)
        p, q = dx * cos(th) + dy * sin(th), dy * cos(th) - dx * sin(th)
        d = hypot(p * 1.35, q) + 0.04 * noise(x, y, 0.25, 0.25, 1654)
        r = 0.2 + 0.17 * rnd(u, v, 1655)
        s, h1 = max(s, smoothstep(d, r, r - 0.04)), max(h1, smoothstep(d, r + 0.09, r + 0.04))
    return s, h1
@pixel(units=1, out="fold")
def folds(x, y):
    a = abs(abs(x - 0.5) - 0.27) + 0.012 * noise(x, y, 0.2, 0.2, 1656)
    return exp(-((a / 0.022) ** 2)) * (0.75 + 0.25 * noise(x, y, 0.1, 0.06, 1657))
o    = ovals()
f    = folds()
gr   = worley(scale=50, bend=0.4, seed=1658)
bump = (1 - 1.4 * gr.f1).clamp()
soft = fbm(freq=4, octaves=6, gain=0.6, seed=1659)
green = mix("#4f8a2a", "#9cc04a", 0.65 * soft + 0.25 * bump)
col  = mix(mix(green, "#cbdc8c", o.halo * 0.8), mix("#3c3320", "#64542e", soft), o.spot)
col  = mix(col, "#d8c07a", f * 0.85) * (0.8 + 0.3 * bump)
material(relief=0.03, tile_size=0.06, base=surface(albedo=col, roughness=(0.55 - 0.45 * wet + 0.2 * (1 - bump)).clamp(0.08, 1), height=0.25 * bump + 0.3 * soft + 0.55 * f))
