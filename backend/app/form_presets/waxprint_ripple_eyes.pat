# Wax print cotton, ripple discs, 60 cm across: big overlapping eyes of rings and dashes in turquoise, orange and navy with wax bubbles
crackle = 0.6   # veins where the wax broke
washed = 0.25   # faded by washing
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=2, out="color f")
def drawn(x, y):
    c = "#e07f2c"
    c = mix(c, "#1f2f55", ink(0.018 - abs(near(x * 1 + y, 0.125)) * 0.7))
    for k in range(4):
        X, Y = (k % 2) + 0.03 * k, floor(k / 2) + 0.5 * (k % 2)
        px, py = near(x - X, 2), near(y - Y, 2)
        r, a = hypot(px, py), atan2(py, px)
        R = 0.5 + 0.015 * sin(24 * a)
        c = mix(c, "#1f2f55", ink(R - r))
        c = mix(c, "#ece2c8", ink(min(0.016 - abs(near(a, 0.15708)) * r, 0.045 - abs(r - 0.43))))
        c = mix(c, "#2f9aa0", ink(0.37 - r))
        c = mix(c, "#1f2f55", ink(min(0.013 - abs(near(r - 0.02, 0.055)), min(0.345 - r, r - 0.2))))
        c = mix(c, "#ece2c8", ink(0.19 - r))
        c = mix(c, "#e07f2c", ink(min(0.16 - r, 0.035 - abs(near(a, 0.7854)) * r)))
        c = mix(c, "#1f2f55", ink(0.075 - r))
        c = mix(c, "#ece2c8", ink(0.03 - r))
    b = noise(x, y, 0.035, 0.035, 311)
    c = mix(c, "#ece2c8", ink(0.02 * (b - 0.72)))
    f = smoothstep(c[0], 60, 225) * 0.6
    return c, f
p    = drawn()
net  = fractures(mode="network", scale=10, width=0.0024, width_var=0.9, wiggle=0.6, branches=0.9, seed=655).depth
blot = fbm(freq=9, octaves=7, gain=0.68, seed=656)
up   = aniso_noise(scale=(170, 26), octaves=3, gain=0.75, seed=657)
over = aniso_noise(scale=(26, 170), octaves=3, gain=0.75, seed=658)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=659)
hang = fbm(freq=3, octaves=4, gain=0.42, seed=660)
vein = net.smoothstep(0.15, 0.6) * p.f * crackle * (0.5 + blot).clamp()
dye  = mix(p.color.blur(0.0009) * (0.8 + 0.35 * blot), "#dcd4c2", washed * (0.1 + 0.3 * blot))
material(relief=0.0093, tile_size=0.6, base=surface(albedo=mix(dye, "#26345c", (1.5 * vein).clamp()) * (0.72 + 0.2 * up + 0.2 * over + 0.16 * fuzz), roughness=0.84 + 0.1 * (fuzz - 0.5) + 0.05 * blot, height=0.5 * hang + 0.05 * (up + over) + 0.03 * fuzz))
