# Scandinavian folk print, 50 cm across: mirrored plants with hearts, tulips and paired birds in red, blue and mustard on white linen
washed = 0.25   # ink lost from the raised yarns
slack = 0.4   # how loosely it hangs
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
def oval(px, py, a, l, w):                   # ellipse round 0, 0, half length l, half width w
    u, v = px * cos(a) + py * sin(a), py * cos(a) - px * sin(a)
    return (1 - hypot(u / l, v / w)) * min(l, w)
@helper
def bend(d, slope):                          # distance to a curve from its height and its slope
    return abs(d) / sqrt(1 + slope * slope)
@helper
def heart(px, py, r):                        # heart, point down
    q = abs(px) / r
    return r * (0.9 - hypot(q * 0.95, (py / r + 0.1) + 0.72 * sqrt(q)))
@pixel(units=2, out="color")
def drawn(x, y):
    c = "#ece7da"
    for k in range(2):
        q, py = near(x - 0.5 - k, 2), near(y - 0.5 - k, 2)
        s = abs(q)
        c = mix(c, "#2f4a6b", ink(min(0.013 - s, min(py + 0.3, 0.44 - py))))
        c = mix(c, "#2f4a6b", ink(0.011 - bend(s - 0.33 * sqrt(clamp((0.3 - py) * 2, 0, 1)), 0.5) - 9 * step(0.3, py) - 9 * step(py, -0.02)))
        c = mix(c, "#c23b34", ink(heart(q, py - 0.42, 0.13)))
        c = mix(c, "#ece7da", ink(heart(q, py - 0.42, 0.075)))
        c = mix(c, "#2f4a6b", ink(0.02 - hypot(q, py - 0.42)))
        for Y, A, L, W in ((0.3, -0.25, 0.3, 0.05), (0.15, -0.75, 0.2, 0.04), (0.0, -0.6, 0.2, 0.04)):
            d, v = leaf(s, py - Y, A, L, W)
            c = mix(c, "#d9a13a", ink(d))
            c = mix(c, "#ece7da", ink(min(d, 0.005 - abs(v))))
        t = min(0.13 - hypot(s * 0.95, py + 0.36), py + 0.44 - 0.09 * abs(near(q, 0.1)) * 10 * 0.6)
        c = mix(c, "#c23b34", ink(t))
        c = mix(c, "#d9a13a", ink(min(t, 0.03 - abs(near(q, 0.1)) - 0.25 * (py + 0.36 + 0.06)) ))
        c = mix(c, "#2f4a6b", ink(0.012 - abs(hypot(s, py + 0.36) - 0.155) - 9 * step(-0.36, -py) ))
        ux, uy = s - 0.34, py + 0.09
        c = mix(c, "#2f4a6b", ink(oval(ux, uy, -0.5, 0.115, 0.06)))
        c = mix(c, "#2f4a6b", ink(0.045 - hypot(ux - -0.085, uy + 0.0 + 0.07) - 9 * 0))
        d, v = leaf(ux - 0.05, uy - 0.02, 0.55, 0.19, 0.03)
        c = mix(c, "#2f4a6b", ink(d))
        c = mix(c, "#d9a13a", ink(oval(ux + 0.0, uy, -0.2, 0.055, 0.026)))
        c = mix(c, "#ece7da", ink(0.01 - hypot(ux + 0.092, uy + 0.08)))
        c = mix(c, "#d9a13a", ink(min(0.016 - abs(uy + 0.065) + 0.5 * (ux + 0.12), -0.12 - ux)))
        fx, fy = near(x - 1.5 - k, 2), near(y - 0.5 - k, 2)
        c = mix(c, "#c23b34", ink(bloom(fx, fy, 0.16, 8, 0.32, 0)))
        c = mix(c, "#ece7da", ink(bloom(fx, fy, 0.1, 8, 0.32, 0)))
        c = mix(c, "#2f4a6b", ink(0.045 - hypot(fx, fy)))
        c = mix(c, "#2f4a6b", ink(0.017 - hypot(abs(fx) - 0.2, fy) ))
        c = mix(c, "#2f4a6b", ink(0.017 - hypot(fx, abs(fy) - 0.2)))
    return c
p    = drawn()
up   = aniso_noise(scale=(70, 7), octaves=4, gain=0.8, seed=157)
over = aniso_noise(scale=(7, 70), octaves=4, gain=0.8, seed=158)
slub = (0.5 * up + 0.5 * over).smoothstep(0.42, 0.7)
fuzz = fbm(freq=110, octaves=4, gain=1.0, seed=159)
hang = fbm(freq=3, octaves=4, gain=0.45, seed=160)
bare = mix("#cfc3a8", "#e4dac4", fuzz)
dye  = mix(p.color.blur(0.0008), bare, washed * (0.5 * slub + 0.25 * fuzz).clamp())
material(relief=0.0085, tile_size=0.5, base=surface(albedo=dye * (0.7 + 0.34 * (0.5 * up + 0.5 * over) + 0.22 * fuzz), roughness=0.9 - 0.08 * slub, height=slack * hang + 0.14 * slub + 0.05 * fuzz))
