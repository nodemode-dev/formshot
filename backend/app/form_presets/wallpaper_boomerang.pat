# Boomerang print, 40 cm across: 1950s boomerangs tumbling over each other, flat colours with thin offset outlines on speckled cream
aged = 0.3   # yellowed and faded
tooth = 0.25   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
pieces = [
    (0.064, 0.051, 4.142, 0.113, "#d9705a"), (0.137, 0.309, 6.089, 0.102, "#39404a"), (0.073, 0.449, 4.594, 0.092, "#39404a"), (0.085, 0.737, 0.826, 0.121, "#5e9c98"),
    (0.047, 0.849, 0.761, 0.102, "#5e9c98"), (0.255, 0.119, 0.469, 0.09, "#5e9c98"), (0.318, 0.358, 6.107, 0.122, "#39404a"), (0.301, 0.552, 6.209, 0.093, "#d9705a"),
    (0.33, 0.681, 1.727, 0.097, "#d9705a"), (0.277, 0.949, 4.179, 0.128, "#a8bfae"), (0.491, 0.155, 5.56, 0.092, "#d9705a"), (0.507, 0.3, 5.82, 0.112, "#5e9c98"),
    (0.552, 0.521, 1.225, 0.092, "#39404a"), (0.497, 0.654, 0.974, 0.112, "#5e9c98"), (0.533, 0.867, 3.507, 0.117, "#5e9c98"), (0.722, 0.116, 1.812, 0.105, "#d9705a"),
    (0.646, 0.3, 3.944, 0.128, "#a8bfae"), (0.641, 0.455, 3.08, 0.12, "#39404a"), (0.656, 0.643, 4.967, 0.106, "#a8bfae"), (0.741, 0.924, 0.515, 0.103, "#39404a"),
    (0.946, 0.05, 3.437, 0.121, "#e4b04a"), (0.932, 0.263, 0.979, 0.093, "#d9705a"), (0.958, 0.498, 3.945, 0.122, "#39404a"), (0.865, 0.688, 2.926, 0.125, "#e4b04a"),
    (0.895, 0.912, 1.439, 0.116, "#e4b04a")]
@pixel(units=1, out="color")
def drawn(x, y):
    c = "#f0ead9"
    c = mix(c, "#c9c2ae", 0.8 * step(0.86, rnd(floor(x * 260), floor(y * 260), 5)))
    for X, Y, A, L, K in pieces:
        px, py = near(x - X, 1), near(y - Y, 1)
        u, v = px * cos(A) + py * sin(A), py * cos(A) - px * sin(A)
        b = v - 0.35 * L + 0.9 * L * (sqrt((u / L) ** 2 + 0.06))
        d = 0.42 * L * sqrt(max(1 - (u / L) ** 2, 0)) - abs(b)
        c = mix(c, K, ink(min(d, L - abs(u))))
        b = v + 0.012 - 0.35 * L + 0.9 * L * (sqrt(((u + 0.01) / L) ** 2 + 0.06))
        d = 0.42 * L * sqrt(max(1 - ((u + 0.01) / L) ** 2, 0)) - abs(b)
        c = mix(c, "#2a2c30", ink(min(0.0018 - abs(d), 1.02 * L - abs(u + 0.01))))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=740)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=741)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=742), amount=0.04, freq=4, seed=743)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=744).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0022, tile_size=0.4, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.45 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
