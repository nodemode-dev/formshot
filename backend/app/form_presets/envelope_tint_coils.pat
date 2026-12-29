# Security envelope lining, coils, 8 cm across: black looped scribble running in rows inside a paper envelope, like one endless pen coil
folds = 0.25   # how far the folds stand up
aged = 0.2   # yellowed
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@pixel(units=12, out="color")
def drawn(x, y):
    c = "#e2dfd6"
    b = 9
    for J in range(2):
        j = floor(y) + J
        t = x + 0.37 * (j % 2)
        for K in range(-3, 4):
            k = floor(t * 3) + K
            q = k / 3 + 0.17
            R = 0.52 + 0.1 * sin(0.5236 * 2 * q) + 0.06 * (rnd(k % 36, j % 12, 891) - 0.5)
            u, v = (t - q) + 0.25 * (y - j), y - j - 0.06 * (rnd(k % 36, j % 12, 892) - 0.5)
            b = min(b, abs(hypot(u * 1.25, v) - R))
    c = mix(c, "#34363c", ink(0.03 + 0.012 * noise(x, y, 0.5, 0.5, 893) - b))
    return c
p    = drawn()
lay  = folded(count=(1, 1), fold=0.5, rumple=0.25, crumple=0.15, stiff=0.9, uneven=0.3, seed=563)
fib  = fbm(freq=110, octaves=5, gain=0.95, seed=564)
pulp = fbm(freq=26, octaves=6, gain=0.72, seed=565)
stn  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=566), amount=0.05, freq=4, seed=567)
tint = mix(p.color.blur(0.0005), p.color * "#e0c994" + "#0a0804", (aged * (0.3 + 0.9 * stn)).clamp()) * (1 - 0.12 * lay.crease)
material(relief=0.0011, tile_size=0.08, base=surface(albedo=tint * (0.88 + 0.12 * fib + 0.1 * pulp), roughness=(0.8 + 0.12 * pulp - 0.05 * fib + 0.1 * lay.crease).clamp(0.12, 1), height=folds * lay.height + 0.06 * fib + 0.05 * pulp))
