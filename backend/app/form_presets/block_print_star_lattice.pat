# Block-printed star lattice, 50 cm across: eight-pointed stars and crosses in white outline with madder, indigo and black fillings, resist printed
washed = 0.3   # ink lost from the raised yarns
slack = 0.3   # how loosely it hangs
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def bloom(px, py, r, n, deep, turn):         # flower outline with n petals
    return r * (1 - deep + deep * abs(cos(0.5 * n * (atan2(py, px) - turn))) ** 0.7) - hypot(px, py)
@pixel(units=4, out="color")
def drawn(x, y):
    px, py = near(x, 1), near(y, 1)
    ax, ay = abs(px), abs(py)
    s = min(max(ax, ay) - 0.27, (ax + ay) * 0.7071 - 0.27)
    c = "#22386a"
    w = "#e8dfca"
    c = mix(c, w, ink(0.02 - abs(s)))
    c = mix(c, "#9c3326", ink(-s - 0.02))
    r, a = hypot(px, py), atan2(py, px)
    c = mix(c, w, ink(0.008 - abs(bloom(px, py, 0.2, 8, 0.2, 0))))
    c = mix(c, "#26242a", ink(bloom(px, py, 0.185, 8, 0.2, 0)))
    c = mix(c, w, ink(min(0.15 - r, 0.012 - abs(near(a, 0.7854)) * r)))
    c = mix(c, "#9c3326", ink(0.06 - r))
    c = mix(c, w, ink(0.022 - r))
    u, v = near(x - 0.5, 1), near(y - 0.5, 1)
    bx, by = abs(u), abs(v)
    t = (bx + by) * 0.7071
    c = mix(c, w, ink(0.008 - abs(t - 0.22) - 9 * step(0.3, max(bx, by))))
    c = mix(c, "#26242a", ink(0.2 - t))
    c = mix(c, w, ink(0.13 * (0.3 + 0.7 * abs(cos(2 * atan2(v, u))) ** 1.5) - hypot(u, v)))
    c = mix(c, "#9c3326", ink(0.03 - hypot(u, v)))
    c = mix(c, w, ink(0.014 - hypot(near(px, 0.5), near(py, 0.5)) - 9 * step(r, 0.3)))
    for X, Y in ((0.5, 0), (0, 0.5)):
        g, h_ = abs(near(x - X, 1)), abs(near(y - Y, 1))
        c = mix(c, w, ink(0.011 - hypot(near(max(g, h_), 0.07), min(g, h_)) - 9 * step(0.13, max(g, h_)) ))
    return c
p    = drawn()
up   = aniso_noise(scale=(70, 7), octaves=4, gain=0.8, seed=106)
over = aniso_noise(scale=(7, 70), octaves=4, gain=0.8, seed=107)
slub = (0.5 * up + 0.5 * over).smoothstep(0.42, 0.7)
fuzz = fbm(freq=110, octaves=4, gain=1.0, seed=108)
hang = fbm(freq=3, octaves=4, gain=0.45, seed=109)
bare = mix("#cfc3a8", "#e4dac4", fuzz)
dye  = mix(p.color.blur(0.0008), bare, washed * (0.5 * slub + 0.25 * fuzz).clamp())
material(relief=0.0085, tile_size=0.5, base=surface(albedo=dye * (0.7 + 0.34 * (0.5 * up + 0.5 * over) + 0.22 * fuzz), roughness=0.9 - 0.08 * slub, height=slack * hang + 0.14 * slub + 0.05 * fuzz))
