# Street map paper, 50 cm across: invented town plan: crooked blocks, yellow main roads, small lanes, parks and a river, folded and opened
folds = 0.7   # how far the folds stand up
aged = 0.2   # yellowed
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=1, out="color")
def drawn(x, y):
    u, v = x + 0.012 * noise(x, y, 0.3, 0.3, 931), y + 0.012 * noise(x, y, 0.3, 0.3, 932)
    D, W = cells(u, v, 0.27, 933)
    d, w = cells(u, v, 0.068, 934)
    b, z = cells(u, v, 0.022, 935)
    c = "#e6ddcb"
    q = min(d, D)
    c = mix(c, "#d3c6b0", ink(min(q - 0.0045, b - 0.0012)))
    if w > 0.86:
        c = mix(c, "#b9d0a0", ink(q - 0.0045))
        c = mix(c, "#8fb07a", ink(min(q - 0.007, 0.0016 - hypot(near(x, 0.0125), near(y, 0.0125)))))
    if w < 0.06:
        c = mix(c, "#d9b9a8", ink(q - 0.0045))
    c = mix(c, "#a59c8c", ink(0.0042 - d))
    c = mix(c, "#f6f3ea", ink(0.0031 - d))
    c = mix(c, "#b5823f", ink(0.0088 - D))
    c = mix(c, "#ecc766", ink(0.007 - D))
    r = y - 0.5 - 0.13 * sin(6.28318 * x) - 0.05 * sin(12.566 * x + 1)
    r = near(r, 1)
    R = 0.026 + 0.006 * noise(x, y, 0.2, 0.2, 936)
    g = R - abs(r) / 1.3
    c = mix(c, "#7f9fae", ink(g + 0.0015))
    c = mix(c, "#a9c9d6", ink(g))
    if D < 0.0088 and g > 0:
        c = mix(c, "#b5823f", ink(0.0088 - D))
        c = mix(c, "#ecc766", ink(0.007 - D))
    t = abs(near(x - 0.3 * sin(6.28318 * y) * 0.5 - 0.2, 1))
    c = mix(c, "#55585e", ink(0.0022 - t / 1.35))
    c = mix(c, "#f6f3ea", ink(min(0.0013 - t / 1.35, 0.004 - abs(near(y, 0.016)))))
    return c
p    = drawn()
lay  = folded(count=(4, 2), fold=0.5, rumple=0.25, crumple=0.15, stiff=0.9, uneven=0.3, seed=543)
fib  = fbm(freq=110, octaves=5, gain=0.95, seed=544)
pulp = fbm(freq=26, octaves=6, gain=0.72, seed=545)
stn  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=546), amount=0.05, freq=4, seed=547)
tint = mix(p.color.blur(0.0005), p.color * "#e0c994" + "#0a0804", (aged * (0.3 + 0.9 * stn)).clamp()) * (1 - 0.12 * lay.crease)
material(relief=0.0064, tile_size=0.5, base=surface(albedo=tint * (0.88 + 0.12 * fib + 0.1 * pulp), roughness=(0.7 + 0.12 * pulp - 0.05 * fib + 0.1 * lay.crease).clamp(0.12, 1), height=folds * lay.height + 0.03 * fib + 0.025 * pulp))
