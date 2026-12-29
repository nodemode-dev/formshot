# Dune slip face, 5 m across: tongues of sliding sand running down below a sharp wind-cut crest, fine ripples on the windward side
slides = 0.6       # how strongly the tongues stand out
@pixel(units=8, out="h lee tongue")
def face(x, y):
    c = 1.4 + 0.45 * noise(x, y * 0 + 1, 3, 3, 111) + 0.12 * noise(x, y * 0 + 2, 1, 1, 112)
    f = (y - c) / 8
    f -= floor(f)
    best, z = 0, 0
    for k in range(2):
        for i in range(-1, 2):
            n = 11 + 6 * k
            gx = floor(x * n / 8) + i
            m = gx % n
            cx = (gx + 0.5 + 0.6 * (rnd(m, k, 113) - 0.5)) * 8 / n
            L = 0.16 + 0.34 * rnd(m, k, 114)
            s = f / L
            wd = (0.2 + 0.3 * s) * (0.75 + 0.5 * rnd(m, k, 115))
            g = abs(x - cx + 0.12 * noise(x, y, 0.7, 1.6, 116)) / wd
            if s < 1 and g < 1:
                e = sqrt(1 - g * g) * smoothstep(s, 1.0, 0.86) * (0.25 + 0.75 * s) * smoothstep(s, 0, 0.12)
                z = max(z, e)
    lee = smoothstep(f, 0, 0.012) * smoothstep(f, 0.56, 0.5)
    h = 1 - f / 0.55 if f < 0.55 else ((f - 0.55) / 0.45) ** 1.15
    return h, lee, z
s    = face()
rip  = warp(waves(shape="saw", freq=(3, 41)), amount=0.03, freq=5, octaves=3, seed=117)
sand = fbm(freq=128, octaves=5, gain=1.0, seed=118)
soft = fbm(freq=4, octaves=5, gain=0.5, seed=119)
col  = mix(mix("#d2ab74", "#dfbf8d", rip), "#c39a62", s.lee) * (0.7 + 0.5 * sand)
col  = mix(col, "#e6cb9d", s.tongue * 0.35)
material(relief=0.16, tile_size=5, base=surface(albedo=col, roughness=0.93, height=s.h + slides * 0.17 * s.tongue + 0.02 * rip * (1 - s.lee) + 0.05 * soft + 0.006 * sand))
