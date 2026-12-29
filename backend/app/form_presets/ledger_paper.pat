# Ledger paper, 25 cm across: pale green account book page: blue writing lines, red double columns and a red heading rule, a little foxed
folds = 0.15   # how far the folds stand up
aged = 0.35   # yellowed
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=1, out="color")
def drawn(x, y):
    x, y = (x + 0.03) % 1, (y + 0.021) % 1
    c = "#dfe6d2"
    j = floor(y * 24)
    c = mix(c, "#cfdcc4", 0.7 * (j % 2))
    c = mix(c, "#7fa3b5", ink(0.0008 - abs(near(y, 0.0416667))))
    for X, K in ((0.09, 1), (0.52, 1), (0.66, 0), (0.7, 0), (0.78, 1), (0.92, 0), (0.96, 0)):
        c = mix(c, "#b85a55", ink(0.0009 - abs(x - X)))
        if K == 1:
            c = mix(c, "#b85a55", ink(0.0009 - abs(x - X - 0.007)))
    c = mix(c, "#b85a55", ink(0.0014 - abs(y - 0.1255)))
    c = mix(c, "#b85a55", ink(0.0008 - abs(y - 0.1295)))
    c = mix(c, "#a98a5a", 0.45 * smoothstep(noise(x, y, 0.045, 0.045, 951) + 0.4 * noise(x, y, 0.015, 0.015, 952), 0.75, 1.0))
    c = mix(c, "#c9b98f", 0.5 * smoothstep(abs(near(x, 1)), 0.06, 0.0))
    return c
p    = drawn()
lay  = folded(count=(1, 1), fold=0.5, rumple=0.25, crumple=0.15, stiff=0.9, uneven=0.3, seed=390)
fib  = fbm(freq=110, octaves=5, gain=0.95, seed=391)
pulp = fbm(freq=26, octaves=6, gain=0.72, seed=392)
stn  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=393), amount=0.05, freq=4, seed=394)
tint = mix(p.color.blur(0.0005), p.color * "#e0c994" + "#0a0804", (aged * (0.3 + 0.9 * stn)).clamp()) * (1 - 0.12 * lay.crease)
material(relief=0.0025, tile_size=0.25, base=surface(albedo=tint * (0.88 + 0.12 * fib + 0.1 * pulp), roughness=(0.84 + 0.12 * pulp - 0.05 * fib + 0.1 * lay.crease).clamp(0.12, 1), height=folds * lay.height + 0.06 * fib + 0.05 * pulp))
