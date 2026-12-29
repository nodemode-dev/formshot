# Flemish coil on deck, 80 cm across: rope wound flat in a tight round mat lying on scrubbed deck boards, tidy ship
fluffy = 0.4       # loose fibres
@helper
def laid(d, t, lay):
    w = asin(clamp(d, -1, 1)) / 1.5708
    s = t + lay * 0.75 * w
    n = floor(s)
    f = s - n - 0.5
    z = sqrt(max(1 - d * d, 0)) * (0.66 + 0.34 * sqrt(max(1 - (f / 0.52) ** 2, 0)))
    return z, n, sin(6.2832 * (2.5 * f - 1.7 * lay * w + 0.6 * t))
@pixel(units=2, out="height id ply deck gap")
def coil(x, y):
    p, q = x - 1, y - 1
    r = hypot(p, q)
    a = atan2(q, p) / 6.2832
    s = r * 15 - a + 0.5
    n = floor(s)
    d = (s - n - 0.5) / 0.52
    if n < 14 and n > 0 or n == 0 and r > 0.0:
        th = n + a
        t = 3.14159 * th * th / 15 * 8.5
        z, m, ply = laid(d, t, 1)
        if z > 0.03:
            return 0.12 + 0.88 * z, 1 + n * 20 + m % 3 + 100 * (floor(t / 9)), ply, 0, 0
    b = y * 4
    j = floor(b)
    f = min(b - j, j + 1 - b)
    return 0.1 * smoothstep(f, 0.02, 0.05), 9000 + j, 0, 1, smoothstep(f, 0.05, 0.025)
k    = coil()
grain = aniso_noise(scale=(3, 220), octaves=5, gain=0.75, seed=1151)
r    = tile_random(k.id, seed=1152).value
fuzz = fbm(freq=150, octaves=5, gain=1.0, seed=1153)
hair = scratches(count=700, length=(0.01, 0.04), width=0.0008, angle_spread=180, curve=0.9, seed=1154)
rope = mix("#8a7450", "#e2cd9e", (0.2 * r + 0.3 * fuzz + 0.18 * k.ply + 0.35 * k.height).clamp()) * (0.4 + 0.6 * k.height)
deck = mix(mix("#8d7a62", "#c2ab8c", (0.75 * grain + 0.35 * r).clamp()), "#2b2622", k.gap)
material(relief=0.032, tile_size=0.8, base=surface(albedo=mix(mix(rope, "#efdfb8", hair * fluffy * 0.5), deck, k.deck), roughness=0.85 - 0.1 * k.deck + 0.06 * fuzz, height=k.height + mix(0.03 * k.ply + 0.03 * fuzz, 0.02 * grain, k.deck)))
