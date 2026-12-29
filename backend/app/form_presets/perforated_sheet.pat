# Perforated steel, 15 cm across: round holes in staggered rows, burr on one rim, a mill finish between
hole_size = 0.3    # radius of a hole, in rows (0.15 to 0.42)
@pixel(units=14, out="height near")
def holes(x, y):
    h = 14 / 16
    best = 9
    for k in range(3):
        j = floor(y / h) + k - 1
        off = 0.5 * (abs(j) % 2)
        i = floor(x - off)
        for q in range(3):
            best = min(best, hypot(x - (i + q - 1 + off + 0.5), y - (j + 0.5) * h))
    return smoothstep(best, hole_size, hole_size + 0.03), best
p    = holes()
a    = aniso_noise(scale=(4, 400), octaves=3, gain=0.75, seed=1)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=2)
burr = (0.05 - abs(p.near - hole_size - 0.05)).smoothstep(0, 0.05)
material(relief=0.014, tile_size=0.15, base=surface(albedo=mix("#a5a7a9", "#cdcfd0", 0.5 * a + 0.4 * soft), metallic=p.height.threshold(0.5), roughness=0.32 + 0.14 * a + 0.08 * soft,
    height=0.9 * p.height + 0.07 * burr + 0.02 * a, opacity=p.height))
