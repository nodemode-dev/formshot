# Miura fold paper, 30 cm across: sheet folded into zigzag rows of slanted parallelograms, crisp ridges and valleys in pale apricot paper
deep = 0.6         # how far it is folded
@pixel(units=8, out="z fc e")
def miura(x, y):
    i = floor(x)
    f = x - i
    zig = f
    if i % 2 == 1:
        zig = 1 - f
    v = y + 0.55 * zig
    j = floor(v)
    g = v - j
    z = zig * 0.55
    h2 = g
    if j % 2 == 1:
        h2 = 1 - g
    e = min(min(f, 1 - f), min(g, 1 - g))
    return 0.5 * h2 + 0.5 * zig * (0.6 + 0.4 * h2), (i % 2) + 2 * (j % 2), e
s    = miura()
fine = fbm(freq=60, octaves=5, gain=0.78, seed=2201)
fib  = scratches(count=900, length=(0.02, 0.08), width=0.0009, angle_spread=360, curve=0.8, seed=2202)
soft = fbm(freq=4, octaves=5, seed=2203)
cr   = (0.03 - s.e).smoothstep(0, 0.025)
fc   = ramp(s.fc / 4, [(0, "#eab38c"), (0.2, "#e2a47c"), (0.45, "#efc09c"), (0.7, "#e8ac84")], interpolation="constant")
material(relief=.05, tile_size=0.3, base=surface(albedo=mix(fc * (0.92 + 0.1 * fine + 0.06 * soft), "#f0dcc8", cr * 0.55 + 0.12 * fib), roughness=0.82 + 0.08 * fine, height=s.z * (0.25 + 1.2 * deep) + 0.012 * fine))
