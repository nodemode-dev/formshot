# Silver filigree, 5 cm across: openwork of twisted wire, tight scrolls set in square frames, a grain of silver in the eye of each
tarnish = 0.4      # black in the twists
@pixel(units=5, out="height solid grain_ id")
def form(x, y):
    x, y = (x + 0.33) % 5, (y + 0.33) % 5
    i, j = floor(x), floor(y)
    sx, sy = 1 - 2 * (i % 2), 1 - 2 * (j % 2)
    dx, dy = (x - i - 0.5) * sx, (y - j - 0.5) * sy
    if i == 4:
        dx = -dx
    r, a = hypot(dx, dy), atan2(dy, dx) / 6.2832
    g = 0.17
    q = r / g - a
    n = round(q)
    d = abs(q - n) * g
    if n + a < 0.6 or n + a > 2.72:
        d = 9
    along = (n + a) ** 2 * 8
    e = 0.5 - max(abs(dx), abs(dy))
    f = abs(e - 0.0)
    if f < d:
        d, along = f, (abs(dx) + abs(dy)) * 14
    d2 = abs(hypot(abs(dx) - 0.5, abs(dy) - 0.5) - 0.17)
    if d2 < d:
        d, along = d2, atan2(0.5 - abs(dy), 0.5 - abs(dx)) * 4
    w = 0.036
    z, so = 0, 0
    if d < w:
        tw = abs(2 * fract(along + d / w * 0.5) - 1)
        z, so = 0.35 + 0.35 * sqrt(1 - (d / w) ** 2) + 0.12 * tw, 1
    k = min(r, hypot(abs(dx) - 0.5, abs(dy) - 0.5)) / 0.085
    gr = 0
    if k < 1:
        z, so, gr = max(z, 0.4 + 0.6 * sqrt(1 - k * k)), 1, 1
    return z, so, gr, 1 + i + 5 * j
m    = form()
fine = fbm(freq=90, octaves=3, gain=0.85, seed=15)
soft = fbm(freq=6, octaves=7, gain=0.66, seed=22)
dull = ((1 - m.height) * 1.2 + soft - 1.1 + 0.6 * tarnish).smoothstep(0, 0.5)
material(relief=0.05, tile_size=0.05, base=surface(albedo=mix(mix("#d5d4cf", "#f0eee8", 0.5 * fine + 0.5 * m.height), "#8b8680", dull * 0.85), metallic=m.solid.threshold(0.5), roughness=0.16 + 0.1 * fine + 0.22 * dull, height=m.height, opacity=m.solid))
