# Suede fringe, 40 cm across: two tiers of long swinging suede strips under a punched band, honey brown
sway = 0.5         # how much the strips swing
@pixel(units=1, out="height id a t band hole")
def tiers(x, y0):
    y = y0 + 0.056
    best, me, aa, tt = 0, 0, 0, 0
    for k in range(3):
        j = floor(y * 2) - k
        m = j % 2
        t = (y * 2 - j) / 1.28
        if t > 0.17 and t < 1.0:
            for p in range(2):
                n = 26
                u = x * n + 0.5 * p + 0.3 * m
                for g in range(3):
                    i = floor(u) + g - 1
                    q = i % n + 40 * p + 90 * m
                    s = t - 0.17
                    c = u - i - 0.5 - sway * 1.6 * s * (rnd(q, 1, 2952) - 0.5) - sway * 1.1 * s * sin(6.2832 * (i % n) / n * 3 + 2 * m)
                    w = 0.42
                    if abs(c) < w and t < 0.93 + 0.07 * rnd(q, 2, 2953):
                        z = 0.12 + 0.24 * t + 0.16 * (1 - p) + 0.16 * rnd(q, 3, 2954) + 0.12 * c * (1 - 2 * (rnd(q, 4, 2955) > 0.5)) + 0.1 * smoothstep(abs(c), w, w - 0.12) 
                        if z > best:
                            best, me, aa, tt = z, 1 + q, c / w, t
    f = y * 2 - floor(y * 2)
    band = smoothstep(f, 0.225, 0.215)
    v = x * 26
    hole = smoothstep(hypot((v - floor(v) - 0.5) / 26, (f - 0.11) / 2), 0.0095, 0.0065)
    if band > 0.5:
        best, me, aa, tt = 0.74 + 0.08 * smoothstep(f, 0.225, 0.19), 500, 0, 0
    return best, me, aa, tt, band, hole * band
f    = tiers()
r    = tile_random(f.id, seed=2961).value
nap  = fbm(freq=40, octaves=6, gain=0.8, seed=2962)
soft = fbm(freq=4, octaves=5, gain=0.55, seed=2963)
col  = mix("#9a6230", "#d3a060", 0.35 * r + 0.35 * nap + 0.3 * soft)
col  = mix(col * (0.4 + 0.65 * f.height.smoothstep(0.1, 0.65)), col * 0.85, f.band)
col  = mix(mix(col, "#e0bb84", abs(f.a).smoothstep(0.82, 0.96) * 0.45 * (1 - f.band)), "#2a190d", f.hole * 0.9)
on   = f.height.smoothstep(0.01, 0.08)
material(relief=0.05, tile_size=0.4, base=surface(albedo=mix("#33200f", col, on), roughness=0.92, height=f.height + 0.035 * nap - 0.12 * f.hole))
