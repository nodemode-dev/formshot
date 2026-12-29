# Batik, diagonal knife waves, 40 cm across: slanting rows of curved blades between beaded bands, soga brown and indigo black on cream, wax crackle
crackle = 0.5   # veins where the wax broke
washed = 0.25   # faded by washing
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=4, out="color f")
def drawn(x, y):
    a, b = (x + y) / 2, (x - y)
    i = floor(b)
    v = b - i - 0.5
    s = near(a * 3 - 0.35 * sin(6.28318 * v) - 0.5 * i, 1)
    c = "#2f2622"
    w = 0.33 * (1 - (v / 0.44) ** 4)
    d = (w - abs(s)) * 0.3
    d = min(d, 0.41 - abs(v))
    c = mix(c, "#8a5228", ink(d))
    c = mix(c, "#ead9b0", ink(min(d, 0.018 - abs(d - 0.016))))
    c = mix(c, "#2f2622", ink(min(d - 0.05, 0.012 - abs(near(v, 0.14)))))
    c = mix(c, "#ead9b0", ink(0.05 - hypot(near(s - 0.5, 1) * 0.33, abs(v) - 0.2)))
    c = mix(c, "#8a5228", ink(0.026 - hypot(near(s - 0.5, 1) * 0.33, abs(v) - 0.2)))
    e = 0.5 - abs(v)
    c = mix(c, "#ead9b0", ink(0.075 - e))
    c = mix(c, "#8a5228", ink(min(0.045 - e, 0.03 - abs(near(a * 12, 1)) / 12)))
    f = smoothstep(c[0], 90, 210)
    return c, f
p    = drawn()
net  = fractures(mode="network", scale=14, width=0.0024, width_var=0.9, wiggle=0.6, branches=0.9, seed=815).depth
blot = fbm(freq=9, octaves=7, gain=0.68, seed=816)
up   = aniso_noise(scale=(170, 26), octaves=3, gain=0.75, seed=817)
over = aniso_noise(scale=(26, 170), octaves=3, gain=0.75, seed=818)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=819)
hang = fbm(freq=3, octaves=4, gain=0.42, seed=820)
vein = net.smoothstep(0.15, 0.6) * p.f * crackle * (0.5 + blot).clamp()
dye  = mix(p.color.blur(0.0009) * (0.8 + 0.35 * blot), "#dcd4c2", washed * (0.1 + 0.3 * blot))
material(relief=0.0076, tile_size=0.4, base=surface(albedo=mix(dye, "#3a2c24", (1.5 * vein).clamp()) * (0.72 + 0.2 * up + 0.2 * over + 0.16 * fuzz), roughness=0.84 + 0.1 * (fuzz - 0.5) + 0.05 * blot, height=0.5 * hang + 0.05 * (up + over) + 0.03 * fuzz))
