# Hibiscus shirt print, 80 cm across: big ruffled hibiscus with long stamens over crossing palm blades, coral and cream on navy rayon
sheen = 0.2   # gloss of the silk
drape = 0.5   # depth of the soft folds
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
def frond(px, py, a, l, w, b):               # leaf along angle a that bows sideways by b: above 0 inside; and the place across it
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    v -= 4 * b * u * u
    return 5.2 * w * u * max(1 - u, 0) ** 0.75 - abs(v) - 0.3 * max(0, abs(u - 0.5) - 0.5), v
blooms = [
    (0.27, 0.25, 0.2, 0.2), (0.77, 0.52, 0.21, 1.1), (0.24, 0.77, 0.19, 2), (0.74, 0.03, 0.16, 0.6)]
blades = [
    (0.677, 0.785, 3.269, 0.351, 0.05, -0.006, "#285a63"), (0.289, 0.148, 1.64, 0.326, 0.05, -0.01, "#3f8279"), (0.835, 0.773, 5.634, 0.302, 0.05, 0.007, "#2f6b6a"),
    (0.92, 0.114, 2.861, 0.387, 0.05, -0.026, "#2f6b6a"), (0.414, 0.099, 4.572, 0.376, 0.05, -0.006, "#285a63"), (0.989, 0.571, 3.154, 0.316, 0.05, 0.008, "#3f8279"),
    (0.233, 0.545, 4.593, 0.38, 0.05, -0.007, "#2f6b6a"), (0.135, 0.493, 3.437, 0.346, 0.05, 0.027, "#3f8279"), (0.594, 0.52, 5.178, 0.349, 0.05, -0.004, "#285a63"),
    (0.866, 0.891, 1.538, 0.303, 0.05, -0.007, "#2f6b6a"), (0.676, 0.652, 5.874, 0.348, 0.05, -0.003, "#3f8279"), (0.735, 0.461, 1.891, 0.368, 0.05, -0.027, "#2f6b6a"),
    (0.311, 0.965, 2.641, 0.346, 0.05, -0.002, "#3f8279"), (0.656, 0.016, 2.743, 0.327, 0.05, -0.025, "#2f6b6a"), (0.43, 0.883, 5.223, 0.32, 0.05, -0.002, "#285a63"),
    (0.811, 0.429, 5.941, 0.315, 0.05, 0.023, "#285a63"), (0.653, 0.95, 5.834, 0.357, 0.05, 0.005, "#3f8279"), (0.211, 0.509, 0.386, 0.377, 0.05, 0.009, "#2f6b6a")]
@pixel(units=1, out="color")
def drawn(x, y):
    c = "#22304f"
    for X, Y, A, L, W, B, K in blades:
        d, v = frond(near(x - X, 1), near(y - Y, 1), A, L, W, B)
        c = mix(c, K, ink(d))
        c = mix(c, "#7fb0a0", ink(min(d, 0.0022 - abs(v))))

    for X, Y, W, T in blooms:
        px, py = near(x - X, 1), near(y - Y, 1)
        r, a = hypot(px, py), atan2(py, px)
        for K in range(5):
            A = T + 1.25664 * K
            u, v = px * cos(A) + py * sin(A), py * cos(A) - px * sin(A)
            ru = 0.006 * sin(60 * a + 5 * K) + 0.004 * sin(97 * a)
            d = 0.5 * W - hypot(u - 0.52 * W, v * 0.92) + ru
            c = mix(c, "#22304f", ink(d + 0.006))
            c = mix(c, "#e8745a", ink(d))
            c = mix(c, "#f3d9c0", 0.8 * ink(min(d, 0.0016 - abs(sin(near(atan2(v, u), 0.16))) * r)) * smoothstep(r, 0.95 * W, 0.4 * W))
            c = mix(c, "#f0b79a", 0.8 * smoothstep(d, 0.022, 0.0) * ink(d))
        c = mix(c, "#a52f3f", ink(bloom(px, py, 0.3 * W, 5, 0.5, T)))
        u, v = px * cos(T + 0.5) + py * sin(T + 0.5), py * cos(T + 0.5) - px * sin(T + 0.5)
        v -= 1.2 * u * u
        c = mix(c, "#f0dca0", ink(min(0.005 - abs(v), min(u, 0.85 * W - u))))
        c = mix(c, "#ecc24a", ink(min(0.006 - hypot(near(u, 0.014), abs(v) - 0.011), min(u - 0.5 * W, 0.9 * W - u))))
    return c
p    = drawn()
fold = warp(fbm(freq=2, octaves=3, gain=0.42, seed=357), amount=0.09, freq=2, octaves=2, seed=358)
rib  = waves(shape="sine", freq=(64, 0))
yarn = aniso_noise(scale=(300, 40), octaves=3, gain=0.8, seed=359)
dust = fbm(freq=100, octaves=4, gain=0.95, seed=360)
material(relief=0.04, tile_size=0.8, base=surface(albedo=p.color.blur(0.0006) * (0.78 + 0.2 * yarn + 0.14 * dust + 0.05 * rib), roughness=(0.62 - 0.4 * sheen + 0.12 * yarn + 0.1 * dust).clamp(0.12, 1), height=drape * fold + 0.008 * yarn + 0.004 * rib))
