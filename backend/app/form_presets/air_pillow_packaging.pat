# Air pillow film, 60 cm across: strips of big inflated plastic cushions with flat welded seams, puckered corners, perforated lines
full = 0.7         # how full they are
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=1, out="height id a b t s")
def pillows(x, y):
    q = 445
    ys = y * 5 + 0.37
    j = floor(ys)
    xs = x * 3 + 0.37
    i = floor(xs)
    u, v = i % 3, j % 5
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t, s = 0, 0
    ea, eb = 0.475 - abs(a), 0.44 - abs(b)
    e = min(ea, eb)
    if e > 0:
        pa_, pb_ = 1 - (abs(a) / 0.475) ** 2.4, 1 - (abs(b) / 0.44) ** 2.4
        d = sqrt(max(pa_ * pb_, 0))
        side = a if eb < ea else b
        puck = sin(side * 55 + 5 * noise(x, y, 0.15, 0.15, q)) * smoothstep(e, 0.16, 0.0) * smoothstep(e, 0, 0.03)
        t = puck
        h = 0.15 + 0.75 * d ** 0.8 + 0.09 * puck
    else:
        s = smoothstep(abs(abs(b) - 0.492), 0.007, 0.003) * (fract(a * 26) > 0.4)
        h = 0.12 - 0.06 * s
    return h, (1 + u + 3 * v) * (h > 0), a, b, t, s
p    = pillows()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=452)
wr   = warp(fbm(freq=10, octaves=4, gain=0.55, mode="ridged", seed=461), amount=0.03, seed=469)
material(relief=0.09, tile_size=0.6, base=surface(albedo=(mix(mix("#a5b9c4", "#eaf0f2", 0.55 * p.height + 0.25 * wr + 0.2 * soft), "#7f929d", p.s * 0.6)) * (1 - 0.4 * vary * tile_random(p.id, seed=480).value),
    roughness=0.07 + 0.08 * wr, height=(p.height * (0.6 + 0.55 * full) + 0.05 * wr) * (0.4 + 1.2 * depth)))
