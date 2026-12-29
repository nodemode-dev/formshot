# Rib knit, 20 cm across: mustard wool in proud double ribs, hollows between them, stitches leaning in pairs
stretch = 0.4      # how far the ribs are pulled apart
@pixel(units=16, out="height id valley")
def ribs(x, y):
    i = floor(x)
    a = x - i - 0.5
    j2 = i % 4
    u = abs(a) * 2
    v = y * 1.35 * 32 / 21.6 - 0.8 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.58) ** 2, 0)) * (0.5 + 0.5 * sqrt(max(1 - ((u - 0.5) / 0.58) ** 2, 0)))
    val = 0
    if j2 > 1.5:
        val = 1
    lift = 0.5 + 0.5 * cos((x - 1) * 6.2832 / 4)
    return h, 1 + i + 16 * ((j + 64) % 32), 1 - lift
k    = ribs()
r    = tile_random(k.id, seed=2).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=3)
hair = scratches(count=700, length=(0.01, 0.05), width=0.001, angle_spread=180, curve=1.0, seed=4)
deep = k.valley.pow(1.2 + stretch)
yarn = mix("#7a5310", "#dda83a", 0.5 * k.height + 0.25 * fuzz + 0.15 * r + 0.15 * (1 - deep)) * (1 - 0.4 * deep)
material(relief=0.045, tile_size=0.2, base=surface(albedo=yarn, roughness=0.92, height=0.6 * (1 - deep) + 0.3 * k.height + 0.04 * fuzz + 0.03 * hair))
