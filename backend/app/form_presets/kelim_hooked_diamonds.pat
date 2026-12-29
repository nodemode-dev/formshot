# Hooked diamond kelim, 1.2 m across: flatwoven wool with stepped diamonds edged in ram horn hooks, slits between colours, brick, petrol, sand and aubergine
worn   = 0.3       # rubbed and faded
abrash = 0.25      # uneven dye from row to row
@pixel(units=96, out="color height id")
def field(x, y):
    i, j = floor(x), floor(y)
    v = floor(j / 48)
    p, q = (i + 0) % 48 - 23.5, j % 48 - 23.5
    a, b = floor(abs(p) / 2) * 2, abs(q)
    d = a * 1.0 + b * 1.0
    who = (floor(i / 48) + v) % 2
    c = "#d3b98c"
    if d < 24:
        c = "#8f3527" if who < 1 else "#245562"
    elif (d < 30) and floor((a - b + 48) / 4) % 2 < 1:
        c = "#8f3527" if who < 1 else "#245562"
    elif d >= 27 and d < 30:
        c = "#8f3527" if who < 1 else "#245562"
    if d < 19:
        c = "#e6d7b4"
    if d < 16:
        c = "#512c40"
    if d < 12 and floor((a - b + 48) / 4) % 2 < 1:
        c = "#d08a3c"
    if d < 7:
        c = "#e6d7b4" if d > 3 else "#8f3527"
    if d > 40:
        c = "#512c40" if d > 43 else "#d08a3c"
    b = y * 2 - floor(y * 2) - 0.5
    z = (0.45 + 0.55 * abs(sin(3.14159 * (x + 0.5 * (floor(y * 2) % 2))))) * sqrt(max(1 - 2.6 * b * b, 0))
    return c, z, 1 + i + 96 * j
k    = field()
r    = tile_random(k.id, seed=755).value
fuzz = fbm(freq=127, octaves=5, gain=1.0, seed=89)
dye  = aniso_noise(scale=(3, 28), octaves=4, gain=0.6, seed=367)
soft = warp(fbm(freq=4, octaves=8, gain=0.66, seed=157), amount=0.04, freq=6, octaves=3, seed=444)
bare = (soft - 0.82 + 0.45 * worn).smoothstep(0, 0.14)
wool = k.color * (0.5 + 0.25 * k.height + 0.4 * fuzz + 0.18 * r + abrash * (dye - 0.5) * 1.6)
material(relief=0.006, tile_size=1.2, base=surface(albedo=mix(wool, "#bda988" * (0.6 + 0.6 * fuzz), bare * 0.55), roughness=0.92 + 0.04 * fuzz, height=(0.6 * k.height + 0.2 * r) * (1 - 0.6 * bare) + 0.12 * fuzz))
