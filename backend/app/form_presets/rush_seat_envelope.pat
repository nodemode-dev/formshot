# Rush seat, 40 cm across: hand-twisted rush cords wound in four triangles that meet in the middle, green gold country chair seat
worn = 0.35        # polished and darkened by sitting
@pixel(units=2, out="height id along tri")
def seat(x, y):
    p, q = x % 1 - 0.5, y % 1 - 0.5
    side = 1 if abs(p) > abs(q) else 0
    a, b = (p, q) if side > 0 else (q, p)
    b = b + 0.004 * noise(x, y, 0.3, 0.3, 921)
    n = floor((b + 0.5) * 22)
    f = (b + 0.5) * 22 - n - 0.5
    s = 1 if a > 0 else -1
    u = a * 22 * 0.8 + f * 0.9 * s
    m = floor(u)
    g = u - m - 0.5
    z = sqrt(max(1 - (f / 0.52) ** 2, 0)) * (0.78 + 0.22 * sqrt(max(1 - (g / 0.55) ** 2, 0)))
    dip = smoothstep(abs(abs(p) - abs(q)), 0, 0.05)
    return z * (0.55 + 0.45 * dip) + 0.18 * (1 - abs(a) * 2) * dip, 1 + n + 30 * side, u + 0.6 * f, dip
k    = seat()
r    = tile_random(k.id, seed=922).value
ply  = 0.5 + 0.5 * sin(k.along * 19)
fuzz = fbm(freq=150, octaves=5, gain=0.9, seed=923)
rub  = warp(fbm(freq=4, octaves=6, gain=0.65, seed=924), amount=0.04, freq=6, octaves=3, seed=925).smoothstep(0.42, 0.65) * worn
rush = ramp((0.55 * r + 0.25 * ply + 0.35 * fuzz - 0.1).clamp(), [(0, "#6f6a3a"), (0.4, "#a3955a"), (0.75, "#c9b67c"), (1, "#dccb96")]) * (0.35 + 0.65 * k.height)
material(relief=0.018, tile_size=0.4, base=surface(albedo=mix(rush, rush * "#c69a62", rub), roughness=0.72 - 0.25 * rub + 0.1 * fuzz, height=k.height + 0.05 * ply + 0.03 * fuzz))
