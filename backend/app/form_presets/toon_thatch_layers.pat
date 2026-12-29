# Toon thatch, 1.6 m across: three thick layers of golden straw with jagged fringes, each bound by a rope, chunky stalks
ragged = 0.6       # how jagged the fringes are
@pixel(units=16, out="height id stalk rope lay")
def thatch(x, y):
    best, me, sk, rp, ly = 0, 0, 0, 0, 0
    p = y / 16 * 3
    for k in range(2):
        j = floor(p) + k - 1
        jj = j % 3
        d = p - j
        xx = x + 0.35 * noise(x, y, 5, 5, 361 + jj)
        q = xx * 2 + 0.5 * jj
        i = floor(q)
        f = q - i - 0.5
        ii = i % 32
        low = 1.1 + 0.32 * ragged * rnd(ii, jj, 362) - 0.35 * abs(f)
        if d < low:
            rr = smoothstep(abs(d - 0.42 - 0.03 * sin(x * 1.1781 + 2 * jj)), 0.07, 0.05)
            hh = 0.15 + 0.5 * d + 0.14 * (1 - 4 * f * f) + 0.08 * rnd(ii, jj, 363) - 0.18 * smoothstep(abs(d - 0.42), 0.24, 0.05)
            if rr > 0.5:
                t = x * 1.5 + d * 9
                hh += 0.24 - 0.12 * abs(t - floor(t) - 0.5)
                ii = 40
            if hh > best:
                best, me, sk, rp, ly = hh, 1 + ii + 50 * jj, 1 - 2 * abs(f), rr, smoothstep(low - d, 0.18, 0.08)
    return best, me, sk, rp, ly
s    = thatch()
r    = tile_random(s.id, seed=364).value
brush = warp(fbm(freq=9, octaves=3, gain=0.45, seed=365), amount=0.03, freq=8, seed=366)
col  = ramp(r, [(0, "#d8a94c"), (0.3, "#e6bf66"), (0.6, "#c4923e"), (0.85, "#efd083")], interpolation="constant")
col  = mix(col * 0.62, col, s.stalk.smoothstep(0.1, 0.45))
col  = mix(col, "#f0dc9c", s.lay * brush.smoothstep(0.4, 0.46) * 0.7)
col  = mix(col, mix("#8a5a34", "#a8743f", brush), s.rope)
material(relief=0.06, tile_size=1.6, base=surface(albedo=mix("#4a3219", col, s.height.smoothstep(0.1, 0.25)), roughness=0.88, height=s.height))
