# Quilted cream leather, 40 cm across: diamond padding with thread stitches
worn  = 0.25       # rubbed paler on the high spots
gloss = 0.58       # shine
gr   = 0.4 + 0.6 * worley(scale=80, bend=0.6, seed=1).border.smoothstep(0, 0.15)
@pixel(units=1, out="pad seam thread")
def quilt(x, y):
    u, v = x * 6 + y * 4, x * 6 - y * 4
    a, b = u - floor(u), v - floor(v)
    ea, eb = min(a, 1 - a), min(b, 1 - b)
    e = min(ea, eb)
    run = v * 9
    if eb < ea:
        run = u * 9
    s = run - floor(run)
    return sqrt(sin(3.14159 * a) * sin(3.14159 * b)), smoothstep(e, 0.035, 0.0), smoothstep(e, 0.02, 0.008) * (abs(s - 0.5) < 0.32)
q    = quilt()
soft = fbm(freq=4, octaves=8, gain=0.64, seed=5)
fine = fbm(freq=120, octaves=4, gain=0.9, seed=6)
rub  = (soft.smoothstep(0.45, 0.7) * q.pad.smoothstep(0.6, 1) * worn).clamp()
hide = mix("#b9ab92", "#dccfb8", (0.65 * gr + 0.35 * soft).clamp()) * (0.86 + 0.28 * fine)
hide = mix(hide, "#eae1cf", rub)
hide = mix(hide * (1 - 0.5 * q.seam), "#eae1cf", q.thread * 0.8)
material(relief=0.035, tile_size=0.4, base=surface(albedo=hide, roughness=(1 - gloss + 0.14 * (1 - gr) - 0.1 * rub + 0.08 * soft).clamp(), height=0.88 * q.pad + 0.035 * gr + 0.05 * q.thread))
