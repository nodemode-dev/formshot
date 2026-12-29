# Cotton dhurrie, 1.2 m across: flat cotton rug in chalky pastels, broad stripes with stepped pyramids along their edges, sky blue, rose and sage
worn   = 0.2       # rubbed and faded
abrash = 0.12      # uneven dye from row to row
@pixel(units=80, out="color height id")
def field(x, y):
    x, y = (x + 0) % 80, (y + 10.3) % 80
    i, j = floor(x), floor(y)
    b = j % 40
    p = abs((i % 20) - 9.5)
    s = floor(p / 2.0)
    c = "#e9e1d0"
    if b < 8:
        c = "#8fb2c0"
    if b >= 8 and b < 13 and s + 0 < 13 - b:
        c = "#8fb2c0"
    if b >= 18 and b < 20:
        c = "#c98f8c"
    if b >= 22 and b < 34:
        c = "#a9b89a"
        if b >= 24 and b < 32 and abs(b - 27.5) + floor(p / 1.5) < 5.5:
            c = "#e9e1d0"
            if abs(b - 27.5) + floor(p / 1.5) < 2.6:
                c = "#c98f8c"
    if b >= 35 and b < 37:
        c = "#c98f8c"
    b = y * 2 - floor(y * 2) - 0.5
    z = (0.45 + 0.55 * abs(sin(3.14159 * (x + 0.5 * (floor(y * 2) % 2))))) * sqrt(max(1 - 2.6 * b * b, 0))
    return c, z, 1 + i + 80 * j
k    = field()
r    = tile_random(k.id, seed=597).value
fuzz = fbm(freq=141, octaves=5, gain=1.0, seed=743)
dye  = aniso_noise(scale=(3, 28), octaves=4, gain=0.6, seed=481)
soft = warp(fbm(freq=4, octaves=8, gain=0.66, seed=811), amount=0.04, freq=6, octaves=3, seed=414)
bare = (soft - 0.82 + 0.45 * worn).smoothstep(0, 0.14)
wool = k.color * (0.5 + 0.25 * k.height + 0.4 * fuzz + 0.18 * r + abrash * (dye - 0.5) * 1.6)
material(relief=0.007, tile_size=1.2, base=surface(albedo=mix(wool, "#d9d0bd" * (0.6 + 0.6 * fuzz), bare * 0.55), roughness=0.92 + 0.04 * fuzz, height=(0.6 * k.height + 0.2 * r) * (1 - 0.6 * bare) + 0.12 * fuzz))
