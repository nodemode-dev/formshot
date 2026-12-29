# Chintz, flowering vine, 80 cm across: glazed cotton with fantastic striped flowers and curling leaves on one winding stem, madder and indigo on cream
washed = 0.3   # faded by washing
creased = 0.35   # creases from handling
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def bloom(px, py, r, n, deep, turn):         # flower outline with n petals
    return r * (1 - deep + deep * abs(cos(0.5 * n * (atan2(py, px) - turn))) ** 0.7) - hypot(px, py)
@helper
def bend(d, slope):                          # distance to a curve from its height and its slope
    return abs(d) / sqrt(1 + slope * slope)
@helper
def frond(px, py, a, l, w, b):               # leaf along angle a that bows sideways by b: above 0 inside; and the place across it
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    v -= 4 * b * u * u
    return 5.2 * w * u * max(1 - u, 0) ** 0.75 - abs(v) - 0.3 * max(0, abs(u - 0.5) - 0.5), v
foliage = [
    (0.5, 0, -2.549, 0.237, 0.05, -0.03, "#5f7f5b"), (0.584, 0.125, -0.788, 0.287, 0.05, 0.03, "#3f6f77"), (0.656, 0.25, 0.867, 0.25, 0.05, -0.03, "#83995a"),
    (0.703, 0.375, 2.81, 0.208, 0.05, 0.03, "#5f7f5b"), (0.72, 0.5, -2.603, 0.262, 0.05, -0.03, "#3f6f77"), (0.703, 0.625, -0.846, 0.238, 0.05, 0.03, "#83995a"),
    (0.656, 0.75, 0.449, 0.245, 0.05, -0.03, "#5f7f5b"), (0.584, 0.875, 2.706, 0.216, 0.05, 0.03, "#3f6f77"), (0.5, 1, -2.414, 0.211, 0.05, -0.03, "#83995a"),
    (0.416, 1.125, -0.567, 0.292, 0.05, 0.03, "#5f7f5b"), (0.344, 1.25, 0.517, 0.277, 0.05, -0.03, "#3f6f77"), (0.297, 1.375, 2.501, 0.275, 0.05, 0.03, "#83995a"),
    (0.28, 1.5, -2.332, 0.229, 0.05, -0.03, "#5f7f5b"), (0.297, 1.625, -0.466, 0.273, 0.05, 0.03, "#3f6f77"), (0.344, 1.75, 0.618, 0.209, 0.05, -0.03, "#83995a"),
    (0.416, 1.875, 2.431, 0.221, 0.05, 0.03, "#5f7f5b")]
@pixel(units=2, out="color")
def drawn(x, y):
    c = "#eee5cf"
    c = mix(c, "#cdb98f", ink(0.006 - hypot(near(x, 0.1), near(y - 0.05 * (round(x * 10) % 2), 0.1))))
    for k in range(3):
        gx, gy = x - 0.6667 * k, y - 0.13 * k * (3 - k)
        c = mix(c, "#6d4a34", ink(0.02 - bend(near(gx - 0.5 - 0.22 * sin(3.14159 * gy), 2), 0.69 * cos(3.14159 * gy))))
        c = mix(c, "#a98458", ink(0.007 - bend(near(gx - 0.493 - 0.22 * sin(3.14159 * gy), 2), 0.69 * cos(3.14159 * gy))))
        for X, Y, A, L, W, B, K in foliage:
            d, v = frond(near(gx - X, 2), near(gy - Y, 2), A, L, W, B)
            c = mix(c, "#33312c", ink(d + 0.007))
            c = mix(c, K, ink(d))
            c = mix(c, "#e8dfb8", ink(min(d, 0.005 - abs(v))))

        for V, S, W in ((0.5, 1, 0.3), (1.5, -1, 0.26)):
            px, py = near(gx - 0.5 - 0.3 * S, 2), near(gy - V, 2)
            r, a = hypot(px, py), atan2(py, px)
            n = 8 - S
            q = bloom(px, py, W, n, 0.2, 0.2)
            c = mix(c, "#33222a", ink(q + 0.008))
            c = mix(c, "#b5403c", ink(q))
            c = mix(c, "#e7b7a2", ink(min(q - 0.012, 0.05 - abs(sin(0.5 * n * (a - 0.2))) * 0.1 - 0.02 + 0.02 * r)))
            c = mix(c, "#7d2230", ink(min(q - 0.02, 0.004 - abs(near(a, 0.1)) * r)))
            q = bloom(px, py, 0.6 * W, 6, 0.24, 0.5)
            c = mix(c, "#33222a", ink(q + 0.006))
            c = mix(c, "#36587f", ink(q))
            c = mix(c, "#a9bfcc", ink(q - 0.022))
            c = mix(c, "#e2b04c", ink(0.24 * W - r))
            c = mix(c, "#7d2230", ink(min(0.2 * W - r, 0.006 - hypot(near(px, 0.026), near(py, 0.026)))))
    return c
p    = drawn()
up   = aniso_noise(scale=(160, 24), octaves=3, gain=0.75, seed=96)
over = aniso_noise(scale=(24, 160), octaves=3, gain=0.75, seed=97)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=98)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=99).smoothstep(0.35, 0.72)
lay  = folded(count=(3, 3), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=100).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0107, tile_size=0.8, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.6 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
