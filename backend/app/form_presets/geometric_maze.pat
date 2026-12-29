# Maze print, 60 cm across: a true labyrinth of one-width paths and round-ended walls, charcoal on putty, no way in or out
washed = 0.2   # ink lost from the raised yarns
slack = 0.4   # how loosely it hangs
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
doors = [1, 2, 3, 0, 2, 1, 1, 0, 3, 1, 1, 0, 2, 2, 2, 1, 0, 1, 3, 0, 3, 1, 0, 3, 1, 2, 1, 2, 1, 1, 1, 2, 2, 3, 0, 1, 3, 0, 3, 0, 2, 1, 0, 3, 1, 0, 2, 2, 3, 1, 0, 2, 2, 1, 3, 3, 2, 1, 2, 1, 2, 1, 0, 2, 3, 2, 1, 2, 0, 3, 3, 0, 1, 1, 1, 2, 3, 0, 2, 1, 2, 1, 2, 0, 3, 1, 3, 1, 2, 2, 1, 2, 3, 0, 1, 2, 1, 2, 2, 3, 0, 1, 0, 1, 2, 3, 0, 3, 2, 2, 3, 0, 2, 1, 1, 2, 3, 1, 0, 0, 3, 0, 1, 0, 2, 2, 2, 2, 3, 2, 1, 1, 1, 1, 2, 3, 2, 3, 0, 1, 1, 2, 2, 0, 3, 1, 1, 1, 0, 2, 2, 1, 1, 2, 2, 0, 3, 1, 0, 3, 1, 1, 1, 0, 2, 3, 2, 1, 1, 2, 2, 3, 2, 1, 3, 2, 3, 2, 2, 0, 3, 0, 1, 0, 0, 2, 1, 2, 0, 2, 2, 0, 1, 2, 3, 1]
@pixel(units=14, out="color")
def drawn(x, y):
    x, y = (x + 0.5) % 14, (y + 0.47) % 14
    c = "#d8d0c0"
    i, j = floor(x), floor(y)
    f, g = x - i, y - j
    m = 14
    a, l, t = doors[i % m + m * (j % m)], doors[(i - 1) % m + m * (j % m)], doors[i % m + m * ((j - 1) % m)]
    d = 9
    if a % 2 == 0:
        d = min(d, 1 - f)
    if a < 2:
        d = min(d, 1 - g)
    if l % 2 == 0:
        d = min(d, f)
    if t < 2:
        d = min(d, g)
    d = min(d, hypot(min(f, 1 - f), min(g, 1 - g)))
    c = mix(c, "#34373c", ink(0.2 - d))
    c = mix(c, "#5b6068", 0.7 * ink(0.05 - d))
    return c
p    = drawn()
up   = aniso_noise(scale=(120, 7), octaves=4, gain=0.8, seed=66)
over = aniso_noise(scale=(7, 120), octaves=4, gain=0.8, seed=67)
slub = (0.5 * up + 0.5 * over).smoothstep(0.42, 0.7)
fuzz = fbm(freq=110, octaves=4, gain=1.0, seed=68)
hang = fbm(freq=3, octaves=4, gain=0.45, seed=69)
bare = mix("#cfc3a8", "#e4dac4", fuzz)
dye  = mix(p.color.blur(0.0008), bare, washed * (0.5 * slub + 0.25 * fuzz).clamp())
material(relief=0.0093, tile_size=0.6, base=surface(albedo=dye * (0.7 + 0.34 * (0.5 * up + 0.5 * over) + 0.22 * fuzz), roughness=0.9 - 0.08 * slub, height=slack * hang + 0.14 * slub + 0.05 * fuzz))
