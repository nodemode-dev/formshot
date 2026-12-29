# Higaki, cypress fence, 35 cm across: slanting woven laths in parallelograms, three thin boards to each, grey and straw
washed = 0.3   # faded by washing
creased = 0.4   # creases from handling
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=8, out="color")
def drawn(x, y):
    x, y = (x + 0.3) % 8, (y + 0.4) % 8
    a, b = x + 0.5 * y, y
    i, j = floor((x + 0.5 * y) / 1), floor(y / 1)
    u, v = x + 0.5 * y - i, y - j
    k = (i + j) % 2
    s, t = v, u
    if k == 1:
        s, t = u, v
    c = mix("#c2ab7c", "#a98f62", k)
    c = mix(c, "#dccb9f", 0.7 * smoothstep(abs(near(s * 3, 1)), 0.1, 0.4))
    c = mix(c, "#4b443c", ink(0.05 - abs(near(s * 3, 1)) / 3 * 1.0 - 0.03))
    c = mix(c, "#4b443c", ink(0.022 - min(s, 1 - s)))
    e = min(t, 1 - t)
    c = mix(c, "#4b443c", ink(0.02 - e))
    c = mix(c, "#4b443c", 0.45 * smoothstep(e, 0.16, 0.02))
    return c
p    = drawn()
up   = aniso_noise(scale=(160, 24), octaves=3, gain=0.75, seed=492)
over = aniso_noise(scale=(24, 160), octaves=3, gain=0.75, seed=493)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=494)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=495).smoothstep(0.35, 0.72)
lay  = folded(count=(3, 3), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=496).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0071, tile_size=0.35, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.88 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
