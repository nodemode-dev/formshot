# Children's rainbow print, 50 cm across: chubby rainbows in earthy pastels standing on clouds, drops and hearts between them
washed = 0.2   # faded by washing
creased = 0.45   # creases from handling
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def heart(px, py, r):                        # heart, point down
    q = abs(px) / r
    return r * (0.9 - hypot(q * 0.95, (py / r + 0.1) + 0.72 * sqrt(q)))
@pixel(units=4, out="color")
def drawn(x, y):
    c = "#f0e8dc"
    for k in range(2):
        px, py = near(x - 0.5 - k, 2), near(y - 0.6 - k, 2)
        s = 1.0
        r = hypot(px, py)
        up = 0.02 - py
        for W, K in ((0.62, "#b5563f"), (0.53, "#dd8f5f"), (0.44, "#eac07a"), (0.35, "#8fae9c"), (0.26, "#5f7f94")):
            c = mix(c, K, ink(min(W - 0.006 - r, up)))
            c = mix(c, "#f0e8dc", ink(min(W - 0.078 - r, up)))
        for S in (-1, 1):
            for U, V, W in ((-0.11, 0.03, 0.085), (0.0, -0.01, 0.12), (0.11, 0.03, 0.09)):
                c = mix(c, "#dcd3c4", ink(min(W + 0.008 - hypot(px - S * 0.4 - U, py - V), 0.098 - py)))
            for U, V, W in ((-0.11, 0.03, 0.085), (0.0, -0.01, 0.12), (0.11, 0.03, 0.09)):
                c = mix(c, "#fbf6ec", ink(min(W - hypot(px - S * 0.4 - U, py - V), 0.09 - py)))
        px, py = near(x - 1.5 - k, 2), near(y - 0.55 - k, 2)
        c = mix(c, "#d98a86", ink(heart(px, py + 0.14, 0.1)))
        for U, V, K in ((-0.18, 0.12, "#5f7f94"), (0.18, 0.12, "#eac07a"), (0, 0.24, "#8fae9c")):
            c = mix(c, K, ink(max(0.042 - hypot(px - U, py - V), min(0.036 - abs(px - U) - 0.42 * (V - py), V - py))))
    return c
p    = drawn()
up   = aniso_noise(scale=(160, 24), octaves=3, gain=0.75, seed=731)
over = aniso_noise(scale=(24, 160), octaves=3, gain=0.75, seed=732)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=733)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=734).smoothstep(0.35, 0.72)
lay  = folded(count=(3, 3), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=735).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0085, tile_size=0.5, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.88 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
