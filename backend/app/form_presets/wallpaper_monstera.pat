# Monstera leaf wallpaper, 90 cm across: big heart-shaped Swiss cheese plant leaves with slits and holes in ink greens on sage
aged = 0.3   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def oval(px, py, a, l, w):                   # ellipse round 0, 0, half length l, half width w
    u, v = px * cos(a) + py * sin(a), py * cos(a) - px * sin(a)
    return (1 - hypot(u / l, v / w)) * min(l, w)
big = [
    (0.18, 0.2, -1.2, 0.4, 0), (0.68, 0.13, -2, 0.37, 1), (0.45, 0.5, 0.3, 0.39, 2), (0.93, 0.47, -1, 0.36, 3), (0.15, 0.76, -2.2, 0.38, 4), (0.66, 0.83, -0.9, 0.41, 5)]
@pixel(units=1, out="color")
def drawn(x, y):
    c = "#c3cdb4"
    for X, Y, A, L, K in big:
        px, py = near(x - X, 1), near(y - Y, 1)
        u, v = (px * cos(A) + py * sin(A)) / L + 0.42, abs(py * cos(A) - px * sin(A)) / L
        r = hypot(u - 0.38, v * 0.98)
        a = atan2(v, u - 0.38)
        e = (0.44 + 0.2 * smoothstep(a, 0.9, 0) * smoothstep(a, -0.1, 0.5) + 0.16 * smoothstep(a, 0.75, 0) - 0.02 * a) - r
        e = min(e, hypot(u + 0.03, v * 1.6) - 0.09)
        s = u - 0.45 * v
        q = near(s - 0.05, 0.135)
        slit = min(0.026 * smoothstep(v, 0.16, 0.4) + 0.004 - abs(q), v - 0.2)
        hole = oval(q, v - 0.115, 1.2, 0.036, 0.015)
        d = min(e, -max(slit, hole)) * L
        c = mix(c, "#7d9170", ink(min(min(e, 1), 1) * 0 - 1))
        b = mix("#1f4a40", "#3f7355", rnd(K, 1, 101))
        b = mix(b, "#6f9c72", 0.5 * step(0, py * cos(A) - px * sin(A)))
        c = mix(c, "#e6e8d0", ink(d + 0.006))
        c = mix(c, b, ink(d))
        c = mix(c, "#a9c196", ink(min(d, 0.0022 - abs(near(s + 0.0175, 0.135)) * L) ))
        c = mix(c, "#a9c196", ink(min(0.0035 - v * L, min(u + 0.35, 0.92 - u) * L)))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=566)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=567)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=568), amount=0.04, freq=4, seed=569)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=570).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0033, tile_size=0.9, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.6 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
