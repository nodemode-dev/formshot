# Tie-dye sunbursts, 1 m across: knotted circles of jagged rings in pink, yellow and turquoise bursting on violet cotton
creased = 0.5   # creases left by the tying
washed = 0.2   # faded by washing
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
knots_ = [
    (0.27, 0.24, 0.3, 0), (0.76, 0.33, 0.25, 1), (0.35, 0.73, 0.27, 2), (0.83, 0.8, 0.28, 3), (0.02, 0.5, 0.16, 1), (0.55, 0.02, 0.18, 2)]
@pixel(units=1, out="color")
def drawn(x, y):
    c = mix("#5a3f8c", "#7f5fae", 0.5 + 0.7 * fbm(x, y, 0.4, 0.4, 371, 6, 0.6))
    for X, Y, W, K in knots_:
        px, py = near(x - X, 1), near(y - Y, 1)
        a = atan2(py, px)
        n = 16 + 3 * K
        r = hypot(px, py) / W + 0.09 * abs(near(a * n / 6.28318 + 0.3 * noise(x, y, 0.08, 0.08, 372), 1)) * 2 + 0.06 * fbm(x, y, 0.08, 0.08, 373, 5, 0.6)
        e = "#e6518a"
        if K == 1:
            e = "#2fa3a8"
        if K == 2:
            e = "#ef9a34"
        c = mix(c, "#ece6ea", smoothstep(abs(r - 0.96), 0.09, 0.02) * 0.9)
        c = mix(c, e, smoothstep(r, 0.9, 0.82))
        c = mix(c, "#ece6ea", smoothstep(abs(r - 0.62), 0.06, 0.02) * 0.9)
        c = mix(c, "#f0d24a", smoothstep(r, 0.57, 0.5))
        c = mix(c, "#ece6ea", smoothstep(abs(r - 0.35), 0.05, 0.015) * 0.8)
        c = mix(c, mix(e, "#4a2f7a", 0.4), smoothstep(r, 0.3, 0.24))
        c = mix(c, "#ece6ea", smoothstep(r, 0.13, 0.09))
    return c
p    = drawn()
up   = aniso_noise(scale=(150, 22), octaves=3, gain=0.75, seed=700)
over = aniso_noise(scale=(22, 150), octaves=3, gain=0.75, seed=701)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=702)
blot = fbm(freq=10, octaves=7, gain=0.7, seed=703)
lay  = folded(count=(3, 4), fold=0.1, rumple=0.6, crumple=0.45, stiff=0.1, seed=704).height
dye  = mix(p.color.blur(0.0014), "#e4dfd3", washed * (0.1 + 0.4 * blot))
material(relief=0.012, tile_size=1, base=surface(albedo=dye * (0.68 + 0.22 * up + 0.22 * over + 0.2 * fuzz), roughness=0.86 + 0.08 * (fuzz - 0.5) + 0.05 * blot, height=creased * lay + 0.05 * (up + over) + 0.03 * fuzz))
