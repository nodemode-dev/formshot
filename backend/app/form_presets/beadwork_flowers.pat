# Beadwork flowers, 12 cm across: glass seed beads sewn in close rows, blue flowers and green leaves on white beads, bright glints
gloss = 0.8   # shine of the glass
dusty = 0.2   # dirt between the beads
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def leaf(px, py, a, l, w):                   # pointed leaf from 0, 0 along angle a: above 0 inside; and the place across it
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    return 4 * w * u * (1 - u) - abs(v) - 0.3 * max(0, abs(u - 0.5) - 0.5), v
@helper
def bloom(px, py, r, n, deep, turn):         # flower outline with n petals
    return r * (1 - deep + deep * abs(cos(0.5 * n * (atan2(py, px) - turn))) ** 0.7) - hypot(px, py)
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
@pixel(units=56, out="color up")
def drawn(x, y):
    q = 0.875
    px, py, i, j = hexat(x, y, q)
    X, Y = (i + 0.5 * (j % 2)) / 56 * 2, j * q / 56 * 2
    c = "#e6e4dc"
    for k in range(2):
        u, v = near(X - 0.5 - k, 2), near(Y - 0.5 - k, 2)
        for A in (0.5, 1.8, 3.6, 4.9):
            d, w = leaf(u, v, A, 0.68, 0.13)
            if d > 0:
                c = "#3f8a5a"
            if d > 0 and abs(w) < 0.03:
                c = "#a5c86a"
        d = bloom(u, v, 0.46, 5, 0.3, 0.3)
        if d > 0:
            c = "#2f4fa0"
        if d > 0.07:
            c = "#4f8fd0"
        if d > 0.17:
            c = "#a9d3ea"
        if hypot(u, v) < 0.15:
            c = "#e2a52f"
        if hypot(u, v) < 0.06:
            c = "#b53a2f"
        u, v = near(X - 1.5 - k, 2), near(Y - 0.5 - k, 2)
        if abs(u) + abs(v) < 0.17:
            c = "#c9423f"
        if abs(u) + abs(v) < 0.07:
            c = "#e2c04f"
    z = rnd(i % 56, j % 64, 731)
    c = c * (0.8 + 0.35 * z)
    r = hypot(px * (1 + 0.1 * (z - 0.5)), py * 1.06)
    up = sqrt(max(1 - (r / 0.49) ** 2, 0))
    hole = smoothstep(hypot(px, py * 0.8), 0.13, 0.07)
    g = smoothstep(hypot(px + 0.16, py + 0.17), 0.13, 0.03)
    gap = step(up, 0.02)
    c = mix(c, "#f0f0ec", 0.7 * g)
    c = mix(c, c * 0.35, 0.8 * hole)
    c = mix(c, "#4a453f", gap)
    return c, up
p    = drawn()
dust = fbm(freq=60, octaves=5, gain=0.8, seed=718)
soft = fbm(freq=4, octaves=4, gain=0.5, seed=719)
col  = p.color * (0.55 + 0.6 * p.up)
material(relief=0.0011, tile_size=0.12, base=surface(albedo=mix(col, "#8f8674", dusty * (1 - p.up) * (0.4 + 0.8 * dust)), roughness=(0.55 - 0.45 * gloss * p.up.smoothstep(0.1, 0.5) + 0.12 * dust).clamp(0.06, 1), height=p.up + 0.35 * soft))
