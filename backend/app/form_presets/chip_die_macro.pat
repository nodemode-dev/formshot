# Chip die, 2 cm across: silicon seen close: memory arrays, logic seas and buses in violet, teal and gold, bond pads round the rim
shimmer = 0.6      # rainbow of the layers
@pixel(units=32, out="t kind z")
def die(x, y):
    x0, y0, w, h, me = 0, 0, 32, 32, 1
    for k in range(5):
        c = floor((0.32 + 0.36 * rnd(me, k, 1261)) * 8) / 8
        if (w > h) or (w == h and rnd(me, k, 1262) > 0.5):
            if x - x0 < w * c:
                w, me = w * c, me * 2
            else:
                x0, w, me = x0 + w * c, w * (1 - c), me * 2 + 1
        else:
            if y - y0 < h * c:
                h, me = h * c, me * 2
            else:
                y0, h, me = y0 + h * c, h * (1 - c), me * 2 + 1
    a, b = x - x0, y - y0
    e = min(min(a, w - a), min(b, h - b))
    k = floor(4 * rnd(me, 1, 1263))
    t = 0.3
    if e < 0.28:
        g = e * 11
        return 0.75 + 0.2 * (abs(g - floor(g) - 0.5) > 0.25), 5, 0.6
    if k == 0:
        u, v = a * 4, b * 6
        t = 0.25 + 0.5 * (abs(u - floor(u) - 0.5) < 0.32) * (abs(v - floor(v) - 0.5) < 0.3)
        u = a / 2
        t *= 0.4 + 0.6 * (abs(u - floor(u) - 0.5) < 0.44)
    elif k == 1:
        u, v = floor(a * 5), floor(b * 3)
        t = 0.2 + 0.7 * rnd(u + 7 * me, v, 1264)
        t *= (abs(b * 3 - v - 0.5) < 0.38)
    elif k == 2:
        u = a * 5
        if w < h:
            u = b * 5
        t = 0.35 + 0.5 * (abs(u - floor(u) - 0.5) < 0.27)
        if rnd(floor(a * 1.2) + 3 * me, floor(b * 1.2), 1265) > 0.72:
            t = 0.9
    else:
        u, v = a / 0.9, b / 0.9
        q = max(abs(u - floor(u) - 0.5), abs(v - floor(v) - 0.5))
        t = 0.3 + 0.55 * (q < 0.36) - 0.3 * (q < 0.2)
    return clamp(t, 0, 1), k, 0.4 + 0.1 * k + 0.25 * t
s    = die()
soft = fbm(freq=3, octaves=4, seed=1266)
fine = fbm(freq=80, octaves=3, gain=0.8, seed=1267)
hue  = ramp(s.kind / 5, [(0, "#6a4aa8"), (0.1, "#2f8f90"), (0.3, "#a8508c"), (0.5, "#4a70b8"), (0.7, "#c8a050"), (0.95, "#d8bc74")], interpolation="constant")
sh   = ramp((s.t * 0.5 + soft * 1.6 - 0.4).fract(), [(0, "#7a4ac0"), (0.33, "#30b0a0"), (0.66, "#d8b050"), (1, "#7a4ac0")])
col  = mix(hue, sh, 0.35 * shimmer) * (0.42 + 0.75 * s.t)
material(relief=0.004, tile_size=0.02, base=surface(albedo=col * (0.95 + 0.1 * fine) + 0.04, roughness=0.18 + 0.12 * fine + 0.1 * s.t, height=s.z))
