# Origami pleated cloth, 30 cm across: tight zigzag folds pressed into polyester, rows of slanted parallelograms tilting to light and dark, ice mint
steep = 0.6        # depth of the folds
@pixel(units=6, out="h_ id e")
def miura(x, y):
    x, y = (x + 0.4) % 6, (y + 0.5) % 6
    v = y * 1.0
    j = floor(v)
    f = v - j
    zig = abs(f + (j % 2) - 2 * floor((f + (j % 2)) / 2) - 1)
    zig = f
    if j % 2 == 1:
        zig = 1 - f
    u = x + 0.55 * zig
    i = floor(u)
    g = u - i
    a = g
    if i % 2 == 1:
        a = 1 - g
    b = f
    if j % 2 == 1:
        b = 1 - f
    e = min(min(g, 1 - g), min(f, 1 - f))
    return 0.72 * a + 0.28 * b, 1 + i % 6 + 7 * (j % 6), smoothstep(e, 0.035, 0.0)
p    = miura()
gx, gy = aniso_noise(scale=(480, 50), octaves=3, gain=0.8, seed=45), aniso_noise(scale=(50, 480), octaves=3, gain=0.8, seed=786)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=659)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=94)
yarn = 0.45 * gx + 0.45 * gy + 0.1 * fine
r    = tile_random(p.id, seed=135).value
body = mix("#84b3a5", "#c4e3d7", (0.55 * yarn + 0.3 * p.h_ + 0.15 * r).clamp())
body = mix(body, "#e2efe8", p.e * 0.5)
material(relief=0.045, tile_size=0.3, base=surface(albedo=body, roughness=0.42 + 0.15 * fine, height=steep * p.h_ + 0.012 * yarn + 0.05 * soft))
