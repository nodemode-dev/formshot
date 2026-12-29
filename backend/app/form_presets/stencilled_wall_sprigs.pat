# Stencilled wall, 1.2 m across: sprigs and rosettes dabbed through a cut stencil, bridges left between the leaves, uneven terracotta on limewash
dab  = 0.5         # how dry the brush was
@pixel(units=4, out="leaf_ bud")
def form(x, y):
    x, y = (x + 0.1) % 4, (y + 0.1) % 4
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5 + 0.012 * noise(x, y, 0.5, 0.5, 256), y - j - 0.5 + 0.012 * noise(x, y, 0.5, 0.5, 263)
    f, g = 0, 0
    if (i + j) % 2 < 0.5:
        if abs(a) < 0.012 + 0.006 * b and b > -0.3 and b < 0.42:
            f = 1
        for k in range(5):
            cy = -0.24 + 0.14 * k
            for s in range(2):
                sg = 1 - 2 * s
                an = -0.75
                u = (a * sg - 0.045) * cos(an) + (b - cy) * sin(an)
                v = (b - cy) * cos(an) - (a * sg - 0.045) * sin(an)
                L = 0.13 + 0.035 * k - 0.01 * k * k * 0.6
                t = u / L
                if t > 0 and t < 1:
                    f = max(f, smoothstep(0.042 * sin(3.1416 * t ** 0.8) - abs(v), 0, 0.006) * (abs(v) > 0.004))
        r = hypot(a, b + 0.37)
        g = smoothstep(r, 0.05, 0.043)
    else:
        r, t = hypot(a, b), atan2(b, a) / 6.2832
        p = abs(fract(t * 8) - 0.5) * 2
        f = smoothstep(0.1 + 0.15 * (1 - p * p) - r, 0, 0.008) * smoothstep(r, 0.085, 0.095) * smoothstep(1 - p, 0.1, 0.16)
        g = max(smoothstep(r, 0.062, 0.055), smoothstep(hypot((fract(t * 16) - 0.5) * r * 6.2832 / 16, r - 0.32), 0.024, 0.018))
    return f, g
m    = form()
d    = fine_detail(size=0.02, specks=0.4, pits=0.25, seed=270)
soft = fbm(freq=6, octaves=9, gain=0.7, seed=277)
gr   = fbm(freq=60, octaves=5, gain=0.85, seed=284)
dry  = (gr + 0.5 * soft - 0.35 - 0.35 * dab).smoothstep(0, 0.22)
wall = palette(colors=["#ddd3bd", "#e6dfcd", "#d2c5aa"], size=0.3, detail=0.6, seed=291) * (0.75 + 0.4 * d.tone)
material(relief=0.0015, tile_size=1.2, base=surface(albedo=mix(mix(wall, "#a8553a", m.leaf_ * dry * 0.92), "#3f6a64", m.bud * dry * 0.92), metallic=0, roughness=0.86 + 0.1 * d.tone, height=0.5 + 0.2 * soft + 0.12 * d.height + 0.05 * max(m.leaf_, m.bud) * dry))
