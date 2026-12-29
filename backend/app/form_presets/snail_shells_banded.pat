# Banded snail shells, 12 cm across: a crowd of little spiral shells in lemon, pink and brown, some with dark stripes
bands = 0.6        # share of striped shells
@pixel(units=6, out="height id s ang")
def snails(x, y):
    best, me, ss, an = 0, 0, 0, 0
    for g in range(25):
        i, j = floor(x) + g % 5 - 2, floor(y) + floor(g / 5) - 2
        u, v = i % 6, j % 6
        dx, dy = x - i - 0.5 * (j % 2) - 0.25 - 0.35 * (rnd(u, v, 2061) - 0.5), y - j - 0.5 - 0.35 * (rnd(u, v, 2062) - 0.5)
        size = 0.5 + 0.12 * rnd(u, v, 2063)
        turn = 6.2832 * rnd(u, v, 2064)
        th = atan2(dy, dx) + turn
        th = th - 6.2832 * floor(th / 6.2832)
        d = hypot(dx, dy) / size
        rim = 0.80 * exp(0.2 * (th / 6.2832))
        if d < rim:
            k = log(rim / max(d, 0.002)) / 0.62
            n = floor(k)
            f = k - n
            z = 0.15 + 0.3 * rnd(u, v, 2065) + 0.32 * (1 - d * 0.75) + 0.2 * sqrt(sin(3.14159 * clamp(f, 0.0, 1)))
            if z > best:
                best, me, ss, an = z, 1 + u + 6 * v, f, th + 6.2832 * n
    return best, me, ss, an
s    = snails()
r    = tile_random(s.id, seed=2071).value
q    = tile_random(s.id, seed=2072).value
hue  = ramp(r, [(0, "#e6c95a"), (0.35, "#eedb8e"), (0.5, "#d99a86"), (0.7, "#c98f5a"), (0.85, "#8a5636"), (1, "#efe6d0")], interpolation="constant")
grow = 0.5 + 0.5 * sin(s.ang * 36)
fine = fbm(freq=80, octaves=4, gain=0.8, seed=2073)
bar  = max((0.09 - abs(s.s - 0.32)).smoothstep(0, 0.03), (0.07 - abs(s.s - 0.62)).smoothstep(0, 0.03)) * (q - 1 + bands).smoothstep(0, 0.02)
col  = mix(hue, "#3f261a", bar) * (0.8 + 0.18 * grow + 0.12 * fine)
on   = s.height.smoothstep(0.02, 0.1)
material(relief=0.12, tile_size=0.12, base=surface(albedo=mix("#3f3a2c", col, on), roughness=0.24 + 0.12 * fine + 0.5 * (1 - on), height=s.height + 0.012 * grow))
