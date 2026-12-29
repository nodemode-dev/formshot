# Sunflower seeds, 12 cm across: tight florets in crossing spirals, dark centres, ochre pollen tips
pollen = 0.5       # pollen on the tips
@pixel(units=12, out="height id a b")
def florets(x, y):
    p, q = x + 0.5 * y, x - 0.5 * y
    v = y
    j = floor(v)
    off = 0.38 * j
    u = x - off
    best, me, aa, bb = 0, 0, 0, 0
    p, q = (x + y) , (2 * x - y)
    i, k = floor(p), floor(q)
    a, b = p - i - 0.5, q - k - 0.5
    e = max(1 - (abs(a) * 2.02) ** 2.4 - (abs(b) * 2.02) ** 2.4, 0)
    return sqrt(e), 1 + (i + 24) % 12 + 12 * ((k + 24) % 12), a, b
f    = florets()
r    = tile_random(f.id, seed=1).value
fine = fbm(freq=60, octaves=5, gain=0.75, seed=2)
soft = fbm(freq=3, octaves=4, gain=0.5, seed=3)
tip  = f.height.smoothstep(0.72, 0.95)
split = (0.07 - abs(f.a - f.b)).smoothstep(0, 0.05) * tip
col  = mix(mix("#23180f", "#5b3a1c", 0.5 * r + 0.5 * fine), "#d39a2c", (tip * (0.4 + 0.8 * soft + 0.3 * r)).smoothstep(0.35, 0.85) * (0.4 + pollen))
material(relief=0.045, tile_size=0.12, base=surface(albedo=mix(col, "#2a1a0e", split * 0.6), roughness=0.72 + 0.1 * fine, height=f.height * (0.8 + 0.2 * r) - 0.12 * split + 0.05 * fine))
