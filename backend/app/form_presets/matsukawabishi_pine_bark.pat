# Pine bark lozenge pattern, 40 cm across: stepped lozenges nested in each other in moss, persimmon and grey, like broken pine bark
washed = 0.3   # faded by washing
creased = 0.4   # creases from handling
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=4, out="color")
def drawn(x, y):
    c = "#59604a"
    for k in range(2):
        px, py = near(x - 0.5 * k, 1), near(y - 0.5 * k, 1)
        ax, ay = abs(px), abs(py)
        e1 = 0.33 - ax * 0.62 - ay
        e2 = 0.155 - ax * 0.62 - abs(ay - 0.24)
        e = max(e1, e2) * 0.85
        c = mix(c, "#e3d7b8", ink(e))
        c = mix(c, "#c4602f", ink(e - 0.03))
        c = mix(c, "#e3d7b8", ink(e - 0.085))
        c = mix(c, "#59604a", ink(e - 0.105))
        c = mix(c, "#e3d7b8", ink(0.075 * (0.4 + 0.6 * abs(cos(2 * atan2(py, px)))) - hypot(px, py)))
    return c
p    = drawn()
up   = aniso_noise(scale=(160, 24), octaves=3, gain=0.75, seed=527)
over = aniso_noise(scale=(24, 160), octaves=3, gain=0.75, seed=528)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=529)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=530).smoothstep(0.35, 0.72)
lay  = folded(count=(3, 3), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=531).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0076, tile_size=0.4, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.88 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
