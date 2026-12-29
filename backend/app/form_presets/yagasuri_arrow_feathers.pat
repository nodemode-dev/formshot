# Yagasuri, arrow feathers, 40 cm across: columns of fletched arrows up and down by turns with ragged dyed edges, violet and white
washed = 0.3   # faded by washing
creased = 0.45   # creases from handling
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=6, out="color")
def drawn(x, y):
    i = floor(x)
    sd = 1 - 2 * (i % 2)
    f = x - i - 0.5
    rag = 0.09 * noise(x, y, 0.035, 0.5, 511) + 0.05 * noise(x, y, 0.017, 0.3, 512)
    v = y * sd + 0.95 * abs(f) + rag
    t = near(v, 2)
    c = "#e9e5de"
    g = min(0.5 - abs(t), 1)
    c = mix(c, "#54407c", ink(g))
    c = mix(c, "#e9e5de", ink(min(g, 0.022 - abs(f))))
    c = mix(c, "#54407c", ink(min(-g, 0.022 - abs(f))))
    c = mix(c, "#e9e5de", ink(0.03 - (0.5 - abs(f))))
    u = near(y * sd + 0.95 * abs(f), 0.125)
    c = mix(c, "#7d6ca3", 0.6 * ink(min(g - 0.03, 0.012 - abs(u))))
    return c
p    = drawn()
up   = aniso_noise(scale=(160, 24), octaves=3, gain=0.75, seed=133)
over = aniso_noise(scale=(24, 160), octaves=3, gain=0.75, seed=134)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=135)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=136).smoothstep(0.35, 0.72)
lay  = folded(count=(3, 3), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=137).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0076, tile_size=0.4, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.88 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
