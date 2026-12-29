# Ruffled tiers, 70 cm across: rows of gathered frills one over the next, wavy hems with a narrow raspberry edge, blush cotton
full = 0.6         # fullness of the frills
@pixel(units=5, out="h_ up hem fold under")
def tier(x, y):
    for k in range(1, -1, -1):
        j = floor(y) - k
        jj = j % 5
        n = 8 + 2 * (jj % 2)
        ph = 6.2832 * rnd(jj, 1, 951)
        w_ = 0.7 * sin(6.2832 * x * n / 5 + ph + 1.4 * noise(x, y, 0.8, 3, 952 + jj)) + 0.3 * sin(6.2832 * x * (2 * n + 1) / 5 + 2 * ph)
        hem_ = 1.13 + 0.08 * w_
        f = y - j
        if f < hem_:
            t = f / hem_
            sh = 0
            if k == 0:
                j2 = (jj + 4) % 5
                n2 = 8 + 2 * (j2 % 2)
                p2 = 6.2832 * rnd(j2, 1, 951)
                z = 0.7 * sin(6.2832 * x * n2 / 5 + p2 + 1.4 * noise(x, y, 0.8, 3, 952 + j2)) + 0.3 * sin(6.2832 * x * (2 * n2 + 1) / 5 + 2 * p2)
                sh = smoothstep(f - 0.13 - 0.08 * z, 0.2, 0.0)
            return 0.2 + 0.5 * t + 0.28 * full * w_ * (0.35 + 0.65 * t), t, smoothstep(hem_ - f, 0.04, 0.025), 0.5 + 0.5 * w_, sh
    return 0, 0, 0, 0, 0
p    = tier()
gx, gy = aniso_noise(scale=(420, 50), octaves=3, gain=0.8, seed=658), aniso_noise(scale=(50, 420), octaves=3, gain=0.8, seed=92)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=683)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=867)
yarn = 0.45 * gx + 0.45 * gy + 0.1 * fine
body = mix("#cf9aa2", "#f0dcdc", (0.55 * p.fold + 0.3 * yarn + 0.15 * p.up).clamp()) * (1 - 0.5 * p.under)
body = mix(body, "#b8435f", p.hem * 0.85)
material(relief=0.05, tile_size=0.7, base=surface(albedo=body, roughness=0.84, height=p.h_ + 0.012 * yarn + 0.04 * p.hem + 0.02 * soft))
