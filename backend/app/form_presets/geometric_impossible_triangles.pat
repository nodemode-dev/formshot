# Impossible triangle print, 50 cm across: three-bar triangles that cannot exist, pointing up and down by turns, coral, navy and mint
washed = 0.12   # faded by washing
creased = 0.35   # creases from handling
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@pixel(units=4, out="color")
def drawn(x, y):
    i, j = floor(x * 2), floor(y)
    c = "#ece6d8"
    for K in range(3):
        n = floor(x * 2 - 0.5) + K - 0.5 * 0
        sd = 1 - 2 * (n % 2)
        px, py = x - n / 2, (y - j - 0.5) * sd - 0.12
        h0 = 0.27 - py
        h1 = 0.27 + py * 0.5 - px * 0.866
        h2 = 0.27 + py * 0.5 + px * 0.866
        m = min(h0, min(h1, h2))
        w = 0.105
        if m > -0.02:
            p = -1
            if h0 < w and h1 >= w * 0 and h2 >= w:
                p = 0
            elif h1 < w and h0 >= w:
                p = 1
            elif h2 < w and h1 >= w:
                p = 2
            elif h0 < w:
                p = 0
            elif h1 < 2 * w and h2 >= 2 * w * 0 + 2 * w:
                p = 0
            elif h2 < 2 * w and h0 >= 2 * w:
                p = 1
            elif h0 < 2 * w and h1 >= 2 * w:
                p = 2
            elif h1 < 2 * w:
                p = 0
            elif h2 < 2 * w:
                p = 1
            e = "#ece6d8"
            if p == 0:
                e = "#e0705a"
            if p == 1:
                e = "#2c3f5c"
            if p == 2:
                e = "#8fc2ae"
            d = min(m, w * 2 - m)
            c = mix(c, "#2b2d33", ink(min(m + 0.012, 2 * w + 0.012 - m)))
            c = mix(c, e, ink(min(d, 1)))
    return c
p    = drawn()
up   = aniso_noise(scale=(160, 24), octaves=3, gain=0.75, seed=289)
over = aniso_noise(scale=(24, 160), octaves=3, gain=0.75, seed=290)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=291)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=292).smoothstep(0.35, 0.72)
lay  = folded(count=(3, 3), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=293).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0085, tile_size=0.5, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.88 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
