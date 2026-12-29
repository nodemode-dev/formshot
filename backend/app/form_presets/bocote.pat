# Bocote, 35 cm across: bold black contour lines looping round blind eyes on olive-gold wood
lines = 0.7  # strength of the black lines
fib  = aniso_noise(scale=(240, 5), octaves=4, gain=0.7, seed=2983)

@pixel(units=1, out="line eye")
def loops(x, y):
    f = 5.5 * fbm(x, y, 0.42, 1.6, 81, 4, 0.42) + 0.18 * fbm(x, y, 0.05, 0.3, 84, 4)
    eye = 0
    for k in range(9):
        cx, cy = rnd(k, 1, 82), rnd(k, 2, 82)
        dx, dy = x - cx - round(x - cx), (y - cy - round(y - cy)) * 0.55
        d = hypot(dx, dy) / (0.05 + 0.05 * rnd(k, 3, 82))
        g = exp(-d * d)
        f += (1.6 + 1.2 * rnd(k, 4, 82)) * g
        eye = max(eye, smoothstep(d, 0.2, 0.06))
    p = f * 3.2
    s = p - floor(p)
    n = floor(p)
    w = 0.16 + 0.34 * rnd(n + 60, 5, 83)
    return smoothstep(abs(s - 0.5), w, w * 0.35), eye
f    = loops()
soft = fbm(freq=3, octaves=6, gain=0.6, seed=1641)
wood = ramp(0.55 * fib + 0.45 * soft, [(0.15, "#9a713a"), (0.5, "#bc9450"), (0.9, "#d9b873")])
wood = mix(wood, "#33241a", (f.line * (0.25 + 0.75 * lines) * (0.7 + 0.5 * fib)).clamp())
material(relief=0.0004, tile_size=0.35, base=surface(albedo=mix(wood, "#271a13", f.eye), roughness=0.26 + 0.1 * fib, height=0.5 + 0.08 * fib + 0.04 * f.line))
