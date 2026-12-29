# Braided leather, 12 cm across: flat three-strand plaits side by side, thongs passing over and under, chestnut and tan
two_tone = 0.6     # difference between light and dark thongs
@pixel(units=5, out="height id a k")
def plait(x, y):
    i = floor(x)
    a = x - i - 0.5
    best, me, aa, kk = 0, 0, 0, 0
    u = i % 5
    v = y * 0.6 + 0.31 * u
    for k in range(3):
        ph = 6.2832 * (v + k / 3)
        c = 0.27 * sin(ph)
        up = 0.5 + 0.5 * cos(2 * ph)
        slope = 0.27 * cos(ph) * 6.2832 * 0.6
        d = (a - c) / sqrt(1 + slope * slope)
        w = 0.15
        if abs(d) < w:
            z = 0.2 + 0.45 * up + 0.3 * sqrt(1 - (d / w) ** 4)
            if z > best:
                best, me, aa, kk = z, 1 + k + 3 * u, d / w, k
    return best, me, aa, kk
p    = plait()
gr   = worley(scale=120, bend=0.6, seed=2812).border.smoothstep(0, 0.16)
soft = fbm(freq=4, octaves=7, gain=0.6, seed=2813)
fine = fbm(freq=110, octaves=4, gain=0.85, seed=2814)
dark = mix("#5a2f18", "#8a4f2a", 0.5 * gr + 0.4 * soft)
pale = mix("#a86e3c", "#d3a06a", 0.5 * gr + 0.4 * soft)
lite = (0.4 - abs(p.k - 1)).threshold(0) * two_tone
col  = mix(dark, pale, (lite * 1.2).clamp()) * (0.86 + 0.24 * fine)
col  = mix(col, "#2c170b", abs(p.a).smoothstep(0.72, 1) * 0.6)
on   = p.height.smoothstep(0.02, 0.12)
rub  = p.height.smoothstep(0.8, 0.95) * soft.smoothstep(0.42, 0.62)
material(relief=0.06, tile_size=0.12, base=surface(albedo=mix("#2a1a12", mix(col.clamp(), "#e0b480", rub * 0.35), on), roughness=0.4 + 0.14 * fine + 0.3 * (1 - on) - 0.1 * rub, height=p.height + 0.02 * gr))
