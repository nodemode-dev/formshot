# Ginkgo leaf wallpaper, 60 cm across: fan-shaped ginkgo leaves with radiating veins and long stalks in ochre and gold on charcoal
aged = 0.3   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
fans = [
    (0.124, 0.14, 0.557, 0.135, 0), (0.062, 0.317, 1.188, 0.132, 1), (0.17, 0.45, 0.964, 0.132, 2), (0.169, 0.697, 3.932, 0.156, 3), (0.087, 0.894, 1.047, 0.151, 4),
    (0.308, 0.129, 2.193, 0.143, 5), (0.331, 0.348, 1.992, 0.138, 6), (0.436, 0.511, 2.019, 0.129, 7), (0.432, 0.724, 3.948, 0.142, 8), (0.434, 0.858, 2.318, 0.153, 9),
    (0.647, 0.114, 4.127, 0.139, 10), (0.633, 0.292, 5.954, 0.131, 11), (0.591, 0.479, 0.994, 0.145, 12), (0.636, 0.652, 1.579, 0.155, 13), (0.593, 0.919, 2.594, 0.126, 14),
    (0.941, 0.115, 1.564, 0.143, 15), (0.847, 0.333, 0.136, 0.137, 16), (0.893, 0.526, 0.651, 0.122, 17), (0.869, 0.71, 2.908, 0.122, 18), (0.842, 0.923, 3.279, 0.158, 19)]
@pixel(units=1, out="color")
def drawn(x, y):
    c = "#30343a"
    g = 0
    for X, Y, A, L, K in fans:
        px, py = near(x - X, 1), near(y - Y, 1)
        u, v = px * cos(A) + py * sin(A) + 0.5 * L, py * cos(A) - px * sin(A)
        r, a = hypot(u, v), atan2(v, u)
        t = clamp(1.12 - abs(a), 0, 2)
        e = L * (0.92 + 0.05 * sin(7 * a + K) + 0.02 * sin(17 * a)) * t ** 0.12 - r
        e = min(e, max(0.0, 1) * r * sin(1.12 - min(abs(a), 1.9)))
        e = min(e, r * abs(sin(a)) - 0.012 * smoothstep(r, 0.45 * L, L))
        st = min(0.0022 - abs(v + 2.2 * u * u * (1 - 2 * (K % 2))), min(-u, u + 0.6 * L))
        b = mix("#b9862f", "#e2c063", rnd(K, 1, 251))
        b = mix(b, "#7d5a22", 0.5 * smoothstep(abs(sin(38 * a)), 0.3, 0.0) + 0.3 * smoothstep(r / L, 0.5, 0.0))
        c = mix(c, "#30343a", ink(e + 0.004))
        c = mix(c, b, ink(e))
        c = mix(c, "#d9b566", ink(st))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=232)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=233)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=234), amount=0.04, freq=4, seed=235)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=236).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0027, tile_size=0.6, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.62 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
