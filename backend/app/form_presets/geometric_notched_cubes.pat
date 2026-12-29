# Isometric notched cubes, 60 cm across: three-tone cubes each with a corner cut away, the eye flips between step and room
washed = 0.15   # ink lost from the raised yarns
slack = 0.4   # how loosely it hangs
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
@pixel(units=7, out="color")
def drawn(x, y):
    x, y = (x + 0.23) % 7, (y + 0.31) % 7
    px, py, i, j = hexat(x, y, 0.875)
    a = atan2(px, -py) + 6.28318
    e = 0.5 - max(abs(px), abs(px) * 0.5 + abs(py) * 0.866)
    k = floor((a) / 2.094395) % 3
    n = floor((a + 1.047198) / 2.094395) % 3
    c = "#e9dcc0"
    if n == 0:
        c = "#4a5a66"
    if n == 1:
        c = "#c9834f"
    if n == 2:
        c = "#e9dcc0"
    if max(abs(px), abs(px) * 0.5 + abs(py) * 0.866) < 0.25:
        if k == 0:
            c = "#c9834f"
        if k == 1:
            c = "#e9dcc0"
        if k == 2:
            c = "#4a5a66"
    c = mix(c, "#2b2f36", 0.35 * ink(0.008 - abs(0.25 - 0.5 + e)))
    return c
p    = drawn()
up   = aniso_noise(scale=(110, 7), octaves=4, gain=0.8, seed=729)
over = aniso_noise(scale=(7, 110), octaves=4, gain=0.8, seed=730)
slub = (0.5 * up + 0.5 * over).smoothstep(0.42, 0.7)
fuzz = fbm(freq=110, octaves=4, gain=1.0, seed=731)
hang = fbm(freq=3, octaves=4, gain=0.45, seed=732)
bare = mix("#cfc3a8", "#e4dac4", fuzz)
dye  = mix(p.color.blur(0.0008), bare, washed * (0.5 * slub + 0.25 * fuzz).clamp())
material(relief=0.0093, tile_size=0.6, base=surface(albedo=dye * (0.7 + 0.34 * (0.5 * up + 0.5 * over) + 0.22 * fuzz), roughness=0.9 - 0.08 * slub, height=slack * hang + 0.14 * slub + 0.05 * fuzz))
