# Constellation wallpaper, 90 cm across: invented star groups joined by fine gold lines on midnight blue, dust of small stars
aged = 0.3   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
links = [
    (0.06, 0.12, 0.15, 0.15, 0.024), (0.15, 0.15, 0.21, 0.1, 0.013), (0.21, 0.1, 0.27, 0.17, 0.021), (0.27, 0.17, 0.36, 0.15, 0.018), (0.36, 0.15, 0.39, 0.23, 0.023),
    (0.39, 0.23, 0.28, 0.25, 0.017), (0.6, 0.08, 0.65, 0.17, 0.023), (0.65, 0.17, 0.63, 0.26, 0.014), (0.63, 0.26, 0.72, 0.3, 0.024), (0.72, 0.3, 0.77, 0.21, 0.017),
    (0.77, 0.21, 0.65, 0.17, 0.014), (0.1, 0.62, 0.18, 0.56, 0.016), (0.18, 0.56, 0.27, 0.58, 0.02), (0.27, 0.58, 0.3, 0.49, 0.012), (0.3, 0.49, 0.39, 0.5, 0.017),
    (0.58, 0.62, 0.65, 0.69, 0.012), (0.65, 0.69, 0.74, 0.67, 0.013), (0.74, 0.67, 0.71, 0.77, 0.014), (0.71, 0.77, 0.78, 0.82, 0.015), (0.42, 0.4, 0.36, 0.48, 0.015),
    (0.36, 0.48, 0.44, 0.55, 0.021), (0.44, 0.55, 0.52, 0.5, 0.017), (0.52, 0.5, 0.5, 0.4, 0.022), (0.5, 0.4, 0.42, 0.4, 0.023)]
@pixel(units=1, out="color gold")
def drawn(x, y):
    c = mix("#222c4e", "#33406a", smoothstep(fbm(x, y, 0.5, 0.5, 141, 5), -0.3, 0.5))
    i, j = floor(x * 44), floor(y * 44)
    r = hypot(x * 44 - i - 0.2 - 0.6 * rnd(i, j, 142), y * 44 - j - 0.2 - 0.6 * rnd(i, j, 143)) / 44
    c = mix(c, "#c9cfe0", ink(0.0022 * rnd(i, j, 144) - r) * step(0.55, rnd(i, j, 145)))
    g = 0
    for X, Y, X1, Y1, S in links:
        px, py = near(x - X, 1), near(y - Y, 1)
        d, t = line(px, py, 0, 0, X1 - X, Y1 - Y)
        l = hypot(X1 - X, Y1 - Y)
        g = max(g, ink(min(0.0017 - d, min(t, 1 - t) * l - 0.02)))
        r, a = hypot(px, py), atan2(py, px)
        g = max(g, ink(S * (0.22 + 0.78 * abs(cos(2 * a)) ** 9) - r))
        g = max(g, ink(0.0008 - abs(r - S * 0.8) - 9 * step(S, 0.019)))
        qx, qy = near(x - X1, 1), near(y - Y1, 1)
        g = max(g, ink(0.0065 - hypot(qx, qy)))
    g = smoothstep(g, 0.35, 0.65)
    return c, g
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=807)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=808)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=809), amount=0.04, freq=4, seed=810)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=811).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
leaf_ = "#dcbf7c" * (0.82 + 0.2 * felt + 0.12 * gr)
material(relief=0.0033, tile_size=0.9, base=surface(albedo=mix(tint * (0.86 + 0.13 * gr + 0.12 * felt), leaf_, p.gold), roughness=mix((0.8 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), 0.3 + 0.2 * felt + 0.1 * hand, p.gold), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old, metallic=p.gold))
