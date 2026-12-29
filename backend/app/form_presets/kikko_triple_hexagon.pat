# Triple hexagon armour pattern, 40 cm across: hexagons joined in threes like interlocking arrowheads, triple outlines in grey, white and rust
washed = 0.3   # faded by washing
creased = 0.4   # creases from handling
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def hexat(x, y, q):                          # nearest point of a six-sided net, step 1, rows q apart: way to it, its column and row
    px, py, ci, cj = 9, 9, 0, 0
    for J in range(2):
        j = floor(y / q) + J
        i = round(x - 0.5 * (j % 2))
        dx, dy = x - i - 0.5 * (j % 2), y - j * q
        if dx * dx + dy * dy < px * px + py * py:
            px, py, ci, cj = dx, dy, i, j
    return px, py, ci, cj
@pixel(units=12, out="color")
def drawn(x, y):
    q = 0.857143
    px, py, i, j = hexat(x, y, q)
    g = (i - floor((j - (j % 2)) / 2) - j) % 3
    G = 100 * (i % 12) + (j % 14)
    e = 9
    for K in range(6):
        A = 1.047198 * K
        s = px * cos(A) + py * sin(A)
        mate = 0
        if g == 0 and (K == 0 or K == 1):
            mate = 1
        if g == 1 and (K == 3 or K == 2):
            mate = 1
        if g == 2 and (K == 4 or K == 5):
            mate = 1
        if mate == 0:
            e = min(e, 0.5 - s)
    c = "#c9c3b4"
    c = mix(c, "#3a3f47", ink(0.05 - e))
    c = mix(c, "#a5502f", ink(min(e - 0.13, 0.22 - e)))
    c = mix(c, "#3a3f47", ink(min(e - 0.3, 0.33 - e)))
    return c
p    = drawn()
up   = aniso_noise(scale=(160, 24), octaves=3, gain=0.75, seed=899)
over = aniso_noise(scale=(24, 160), octaves=3, gain=0.75, seed=900)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=901)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=902).smoothstep(0.35, 0.72)
lay  = folded(count=(3, 3), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=903).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0076, tile_size=0.4, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.88 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
