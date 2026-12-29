# Art Deco fan carpet, 90 cm across: stacked fans with rays in black, teal and old gold, twenties theatre foyer carpet
worn   = 0.12       # worn thin by feet
abrash = 0.1      # uneven dye from row to row
@pixel(units=144, out="color height id")
def field(x, y):
    i, j = floor(x), floor(y)
    best = 9
    c = "#23262b"
    for m in range(2):
        v = floor(j / 24) + 1 - m
        o = 24 * (v % 2)
        p, q = (i + o) % 48 - 23.5, 24 * v + 24 - j - 0.5
        r = hypot(p, q)
        if r < 24.4 + 0 and q > 0 or r < 24.4:
            t = atan2(p, max(q, 0.01)) 
            if r < 24.4:
                c = "#c19a4b"
                if r < 22.6:
                    c = "#1f4f55" if (floor((t + 1.5708) / 3.14159 * 9) % 2) < 1 else "#23262b"
                if abs(r - 15) < 0.9:
                    c = "#c19a4b"
                if r < 14:
                    c = "#d8c9a0" if (floor((t + 1.5708) / 3.14159 * 18) % 2) < 1 else "#1f4f55"
                if r < 7:
                    c = "#c19a4b"
                if r < 5:
                    c = "#23262b"
    a, b = x - i - 0.5, y - j - 0.5
    z = sqrt(max(1 - 3.0 * (a * a + b * b), 0))
    return c, z, 1 + i + 144 * j
k    = field()
r    = tile_random(k.id, seed=31).value
fuzz = fbm(freq=123, octaves=5, gain=1.0, seed=605)
dye  = aniso_noise(scale=(3, 28), octaves=4, gain=0.6, seed=451)
soft = warp(fbm(freq=4, octaves=8, gain=0.66, seed=361), amount=0.04, freq=6, octaves=3, seed=72)
bare = (soft - 0.82 + 0.45 * worn).smoothstep(0, 0.14)
wool = k.color * (0.5 + 0.25 * k.height + 0.4 * fuzz + 0.18 * r + abrash * (dye - 0.5) * 1.6)
material(relief=0.006, tile_size=0.9, base=surface(albedo=mix(wool, "#a3937a" * (0.6 + 0.6 * fuzz), bare * 0.55), roughness=0.94 + 0.04 * fuzz, height=(0.6 * k.height + 0.2 * r) * (1 - 0.6 * bare) + 0.12 * fuzz))
