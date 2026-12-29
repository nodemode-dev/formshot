# Pargeting, 1.8 m across: raised plaster ornament of an English cottage, tendrils with leaves and round flowers in roped frames, buttery limewash
worn = 0.35        # softened by coats of limewash
grime = 0.3        # dust in the hollows
@pixel(units=8, out="h1 id")
def lay(x, y):
    i, j = floor(x / 4), floor(y / 4)
    px, py = x - 4 * i - 2, y - 4 * j - 2
    ax, ay = abs(px), abs(py)
    m = max(ax, ay)
    along = px if ay > ax else py
    rope = smoothstep(abs(m - 1.72), 0.13, 0.0) * (0.72 + 0.28 * sin(19 * along + 14 * (m - 1.72)))
    sx = px * (1 - 2 * ((i + j) % 2))
    h = 0
    r = hypot(sx, py)
    a = atan2(py, sx)
    pet = 0.40 * (0.72 + 0.28 * abs(cos(2.5 * a + 0.4)))
    h = smoothstep(r, pet, pet - 0.16) * (0.55 + 0.45 * smoothstep(r, 0.05, 0.25))
    h = max(h, 0.95 * smoothstep(r, 0.14, 0.05))
    for k in range(4):
        t = 1.5707963 * k
        u, v = sx * cos(t) + py * sin(t), -sx * sin(t) + py * cos(t)
        q, w1 = u - 1.02, v - 0.62
        rr = hypot(q, w1)
        an = atan2(w1, q) / 6.2831853 + 0.5
        sp = rr - 0.16 - 0.36 * an
        h = max(h, 0.6 * smoothstep(abs(sp), 0.075, 0.0) * (rr < 0.62))
        h = max(h, 0.75 * smoothstep(rr, 0.13, 0.03))
        for g in range(3):
            tt = 0.9 + 1.5 * g
            cx, cy = 1.02 + 0.52 * cos(tt - 1.2), 0.62 + 0.52 * sin(tt - 1.2)
            dx, dy = u - cx, v - cy
            l, s = dx * cos(tt) + dy * sin(tt), -dx * sin(tt) + dy * cos(tt)
            q2 = 1 - (l / 0.22) ** 2 - (s / (0.10 * (1.15 - 1.8 * l))) ** 2
            h = max(h, 0.7 * smoothstep(q2, 0, 0.6) * (0.75 + 0.25 * smoothstep(abs(s), 0, 0.03)) * (m < 1.6))
    return max(h, rope), 1 + i + 2 * j
w    = lay()
lift = mix(w.h1, w.h1.blur(0.004) * 1.1, 0.4 + 0.6 * worn)
d    = fine_detail(size=0.02, specks=0.4, pits=0.35, seed=1211)
soft = fbm(freq=6, octaves=7, gain=0.62, seed=1212)
brush = aniso_noise(scale=(12, 130), octaves=3, seed=1213)
low  = 1 - cavity(lift, radius=0.012, strength=5)
wall = mix("#d3b982", "#e6d3a4", 0.5 * soft + 0.5 * lift) * (0.65 + 0.7 * d.tone)
wall = mix(wall, "#8c7853", (low * (0.35 + grime) * (0.5 + soft)).clamp(0, 0.75))
material(relief=0.022, tile_size=1.8, base=surface(albedo=wall, roughness=0.92, height=lift + 0.05 * soft + 0.03 * brush + 0.04 * d.height))
