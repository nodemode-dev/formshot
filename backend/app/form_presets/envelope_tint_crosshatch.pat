# Security envelope lining, hatching, 8 cm across: the grey-blue inside of a business envelope, crossed wavy hatching that shimmers so nothing shows through
folds = 0.25   # how far the folds stand up
aged = 0.12   # yellowed
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=1, out="color")
def drawn(x, y):
    c = "#dfe3e6"
    a = near(x * 30 + 1.1 * sin(6.28318 * 2 * y) + 0.5 * sin(6.28318 * (3 * y + x)), 1)
    b = near(y * 30 + 1.1 * sin(6.28318 * 2 * x + 0.7) + 0.5 * sin(6.28318 * (3 * x - y)), 1)
    s = 0.2 + 0.09 * sin(6.28318 * 2 * x) * sin(6.28318 * 2 * y)
    c = mix(c, "#54708f", ink((s - abs(a)) / 30))
    c = mix(c, "#54708f", ink((0.4 - s - abs(b)) / 30))
    c = mix(c, "#dfe3e6", 0.5 * ink((0.1 - max(abs(a), abs(b))) / 30))
    return c
p    = drawn()
lay  = folded(count=(1, 1), fold=0.5, rumple=0.25, crumple=0.15, stiff=0.9, uneven=0.3, seed=632)
fib  = fbm(freq=110, octaves=5, gain=0.95, seed=633)
pulp = fbm(freq=26, octaves=6, gain=0.72, seed=634)
stn  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=635), amount=0.05, freq=4, seed=636)
tint = mix(p.color.blur(0.0005), p.color * "#e0c994" + "#0a0804", (aged * (0.3 + 0.9 * stn)).clamp()) * (1 - 0.12 * lay.crease)
material(relief=0.0011, tile_size=0.08, base=surface(albedo=tint * (0.88 + 0.12 * fib + 0.1 * pulp), roughness=(0.8 + 0.12 * pulp - 0.05 * fib + 0.1 * lay.crease).clamp(0.12, 1), height=folds * lay.height + 0.06 * fib + 0.05 * pulp))
