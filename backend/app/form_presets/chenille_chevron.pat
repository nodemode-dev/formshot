# Chenille upholstery, 24 cm across: soft fat cords in petrol and sand laid as a chevron, crushed at random
@pixel(units=16, out="height id row")
def cords(x, y):
    i = floor(x / 2)
    a = x - 2 * i
    if i % 2 > 0.5:
        a = 2 - a
    v = (y + a * 0.8) * 1.5
    j = floor(v)
    f = v - j - 0.5
    return sqrt(max(1 - (f / 0.54) ** 2, 0)), 1 + i + 8 * ((j + 48) % 24), (j + 48) % 6
c    = cords()
r    = tile_random(c.id, seed=2).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=3)
crush = fbm(freq=10, octaves=5, gain=0.6, seed=4)
bare = 0.3         # crushed, shiny pile
petrol = mix("#123c48", "#3f8796", 0.5 * fuzz + 0.3 * crush + 0.2 * r)
sand = mix("#a08a68", "#e2d2b2", 0.5 * fuzz + 0.3 * crush + 0.2 * r)
col  = mix(petrol, sand, (c.row - 3.5).smoothstep(0, 0.1)) * (0.45 + 0.6 * c.height)
material(relief=0.018, tile_size=0.24, base=surface(albedo=col, roughness=0.9 - 0.25 * bare * crush.smoothstep(0.5, 0.8), height=0.8 * c.height + 0.14 * fuzz + 0.1 * crush))
