# Torn paper collage, 40 cm across: ripped pieces of painted, kraft and tissue paper pasted over each other, white furry tears, wrinkles from the paste
@pixel(units=4, out="height id rm p1")
def rip(x, y):
    best, me, o_rm, o_p1 = 0, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 4, j % 4
            for k in range(2):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 2401 + q)), y - j - (0 + 1 * rnd(a0, b0, 2402 + q))
                an = 1.4 * (rnd(a0, b0, 2403 + q) - 0.5)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 2404 + q)
                s1, s2 = 0.55 + 0.35 * lf, 0.4 + 0.3 * rnd(a0, b0, 2404 + q)
                jg = 0.12 * noise(x, y, 0.6, 0.6, 2405 + q) + 0.06 * noise(x, y, 0.2, 0.2, 2406 + q) + 0.03 * noise(x, y, 0.06, 0.06, 2407 + q)
                e = min(s1 - abs(u), s2 - abs(v)) + jg
                hh = 0.15 + 0.7 * rnd(a0, b0, 2408 + q) + 0.05 * smoothstep(e, 0, 0.04)
                ty = 0.02 + 0.09 * (0.5 + 0.5 * noise(x, y, 0.4, 0.4, 2409 + q)) * (u + v > 0)
                rm = e - ty
                p1 = u
                if e > 0 and hh > best:
                    best, me, o_rm, o_p1 = hh, 1 + a0 + 4 * b0 + 16 * k, rm, p1
    return best, me, o_rm, o_p1
wrinkle = 0.5      # wrinkles from the paste
s    = rip()
r    = tile_random(s.id, seed=2410).value
br   = warp(aniso_noise(scale=(70, 9), octaves=4, gain=0.7, seed=2411), amount=0.04, freq=4, seed=2412)
fib  = scratches(count=2600, length=(0.008, 0.03), width=0.0009, angle_spread=360, curve=1, seed=2413)
wr   = warp(fbm(freq=6, octaves=4, gain=0.5, mode="ridged", seed=2414), amount=0.05, freq=5, seed=2415).smoothstep(0.6, 1)
tooth = fbm(freq=70, octaves=4, gain=0.8, seed=2416)
hue  = ramp(r, [(0, "#c88a54"), (0.16, "#2f5a6e"), (0.32, "#e2b44a"), (0.46, "#b8483a"), (0.6, "#d8cdb8"), (0.74, "#6a8a72"), (0.88, "#e0a498")], interpolation="constant")
col  = hue * (0.84 + 0.2 * br + 0.08 * tooth) * (1 - 0.18 * wr * wrinkle)
core = (0.004 - s.rm).smoothstep(0, 0.01)
col  = mix(col, mix("#dcd6ca", "#f0ece4", fib), core)
material(relief=.008, tile_size=0.4, base=surface(albedo=mix("#8f7a62", col, s.height.smoothstep(0.02, 0.05)), roughness=0.8 + 0.1 * tooth, height=0.7 * s.height - 0.05 * core + 0.04 * fib * core + 0.14 * wrinkle * wr + 0.03 * tooth))
