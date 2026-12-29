# Rotary-cut fir plywood, 1.2 m across: wild orange cathedral bands peeled round the log, with boat-shaped patches let into the sheet
wild  = 0.6  # contrast of the bands
patches= 0.4  # how many repair patches
@pixel(units=6, out="late boat rim id")
def peel(x, y):
    boat, rim, me, sx, sy = 0, 0, 0, 0, 0
    for m in range(-1, 2):
        for n in range(-1, 2):
            i, j = floor(x) + m, floor(y) + n
            u, v = i % 6, j % 6
            if rnd(u, v, 781) < 0.5 * patches:
                dx, dy = x - i - 0.2 - 0.6 * rnd(u, v, 782), y - j - 0.2 - 0.6 * rnd(u, v, 783)
                e = 0.11 * (1 - (dy / 0.36) ** 2) - abs(dx)
                if e > 0 and abs(dy) < 0.36:
                    boat, me, sx = 1, 1 + u + 6 * v, 2.3 * rnd(u, v, 784) + 1
                    rim = smoothstep(e, 0.014, 0.004)
    X = x + sx
    p = 2.2 * fbm(X, y, 1.8, 7, 785, 4, 0.42) * 3 + 0.06 * fbm(X, y, 0.12, 1.2, 786, 4, 0.7) + 0.5 * X * (sx > 0)
    s = p - floor(p)
    return smoothstep(s, 0.25, 0.92) * (1 - smoothstep(s, 0.95, 1)), boat, rim, me
f    = peel()
fib  = aniso_noise(scale=(260, 8), octaves=5, gain=0.75, seed=3119)
lathe = scratches(count=900, length=(0.02, 0.08), width=0.0009, angle=90, angle_spread=4, seed=3401)
t    = (0.3 + wild * 0.75 * f.late + 0.35 * (fib - 0.5)).clamp()
wood = ramp(t, [(0.05, "#e3bb82"), (0.35, "#d49d5f"), (0.65, "#b56f38"), (1, "#8a4723")]) * (1 - 0.08 * f.boat)
wood = mix(wood, "#6b3d20", max(f.rim * 0.7, lathe * 0.35))
material(relief=0.0012, tile_size=1.2, base=surface(albedo=wood, roughness=0.62 + 0.08 * fib, height=0.6 + 0.16 * f.late + 0.08 * fib - 0.2 * lathe - 0.2 * f.rim))
