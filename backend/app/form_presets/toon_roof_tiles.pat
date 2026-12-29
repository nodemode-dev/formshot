# Toon roof, 1.6 m across: fat rounded tiles in blue, thick lips with a light stripe, two shades and a stray crooked one
crooked = 0.5      # how crooked the tiles sit
@pixel(units=6, out="height id lip u")
def tiles_(x, y):
    best, me, lp, uu = -9, 0, 0, 0
    for k in range(3):
        j = floor(y) + k - 2
        jj = (j + 6) % 6
        off = 0.5 * (jj % 2)
        for m in range(2):
            i = floor(x - off - 0.5) + m
            ii = (i + 6) % 6
            q = crooked * (rnd(ii, jj, 1) - 0.5)
            a, d = x - off - i - 0.5, y - j - 0.12 * q
            a += 0.14 * q * d
            low = 1.32 + 0.24 * sqrt(max(1 - (2 * a) ** 2 * 0.9, 0))
            e = min(low - d, 0.485 - abs(a))
            if d > 0 and e > 0:
                h = 0.12 + 0.4 * d + 0.22 * smoothstep(e, 0, 0.16) + 0.05 * rnd(ii, jj, 2)
                if h > best:
                    best, me, lp, uu = h, 1 + ii + 6 * jj, smoothstep(low - d, 0.24, 0.2) * smoothstep(low - d, 0.07, 0.1), a
    return best, me, lp, uu
s    = tiles_()
r    = tile_random(s.id, seed=1).value
brush = warp(fbm(freq=10, octaves=3, gain=0.45, seed=2), amount=0.03, freq=8, seed=3)
col  = ramp(r, [(0, "#3f6fa8"), (0.35, "#4f86bd"), (0.65, "#365f96"), (0.9, "#6a9ccb")], interpolation="constant")
col  = mix(col * 0.86, col * 1.1, brush.smoothstep(0.46, 0.53))
col  = mix(col, "#b9dcf0", s.lip * brush.smoothstep(0.36, 0.44) * 0.75)
material(relief=0.055, tile_size=1.6, base=surface(albedo=mix("#23304a", col, s.height.smoothstep(0.02, 0.12)), roughness=0.75, height=s.height))
