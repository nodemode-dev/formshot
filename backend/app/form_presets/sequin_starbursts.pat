# Sequin and bugle bead starbursts, 30 cm across: cupped sequins held by a bead, rays of glass bugles between, silver and rose on black tulle
glitter = 0.8   # shine of the sequins
slack = 0.4   # folds of the tulle
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def hexat(x, y, q):                          # nearest point of a six-sided net, step 1, rows q apart: way to it, its column and row
    px, py, ci, cj = 9, 9, 0, 0
    for J in range(2):
        j = floor(y / q) + J
        i = round(x - 0.5 * (j % 2))
        dx, dy = x - i - 0.5 * (j % 2), y - j * q
        if dx * dx + dy * dy < px * px + py * py:
            px, py, ci, cj = dx, dy, i, j
    return px, py, ci, cj
@pixel(units=2, out="color metal up br")
def drawn(x, y):
    m, up, br = 0, 0, 0
    c = "#2a282e"
    for k in range(2):
        for G, R, N in ((0, 0.5, 14), (1, 0.32, 10)):
            px, py = near(x - 0.5 - G - k, 2), near(y - 0.5 - k, 2)
            r, t = hypot(px, py), atan2(py, px)
            s = 6.28318 / N
            for Z, F, W, K in ((0.55, 0, 0.062, "#d9dbe0"), (0.98, 0.5, 0.05, "#e0a9ac"), (1.3, 0, 0.032, "#d9dbe0")):
                q = near(t - F * s, s)
                u, v = r * cos(q) - Z * R, r * sin(q)
                e = hypot(u, v) / W
                if e < 1:
                    m, c = 1, K
                    up = 0.25 + 0.5 * e * e
                    br = 0.75 + 0.25 * sin(6 * atan2(v, u) + 9 * floor(t / s + 0.5 - F))
                if e < 0.3:
                    m, c, up, br = 0, "#e8e6e2", 0.9 * sqrt(1 - (e / 0.31) ** 2) + 0.3, 1
            q = near(t - 0.5 * s, s)
            for A, B in ((0.2, 0.42), (0.47, 0.72)):
                u, v = r * cos(q) - 0.5 * (A + B) * R * 1.05, r * sin(q)
                if abs(u) < 0.5 * (B - A) * R and abs(v) < 0.0125:
                    m, c, up, br = 0, "#b9a7c4", 0.55 * sqrt(1 - (v / 0.0126) ** 2) + 0.2, 0.7 + 0.3 * sqrt(1 - (v / 0.0126) ** 2)
            e = r / 0.075
            if e < 1:
                m, c, up, br = 1, "#e0a9ac", 0.3 + 0.5 * e * e, 0.8 + 0.2 * cos(10 * t)
            if e < 0.32:
                m, c, up, br = 0, "#e8e6e2", 1.0 * sqrt(1 - (e / 0.33) ** 2) + 0.25, 1
    net = 0
    if up < 0.01:
        a, b = near(x + 0.577 * y, 0.03125 * 1.0), near(y, 0.03125)
        px, py, i, j = hexat(x * 28, y * 28, 0.875)
        net = smoothstep(max(abs(px), abs(px) * 0.5 + abs(py) * 0.866), 0.4, 0.46)
        c = mix("#222126", "#4a4650", net)
        up = 0.1 * net
        br = 0.8
    return c, m, up, br
p    = drawn()
dust = fbm(freq=90, octaves=4, gain=0.9, seed=611)
hang = fbm(freq=3, octaves=4, gain=0.45, seed=612)
on   = p.up.smoothstep(0.12, 0.2)
material(relief=0.0035, tile_size=0.3, base=surface(albedo=p.color * (0.72 + 0.26 * p.br + 0.08 * dust), roughness=mix(0.85, (0.62 - 0.5 * glitter + 0.12 * dust).clamp(0.08, 1), on), height=slack * hang + 0.6 * p.up, metallic=p.metal))
