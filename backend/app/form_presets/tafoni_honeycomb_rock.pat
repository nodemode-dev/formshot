# Tafoni, 1.6 m across: salt-eaten sandstone full of rounded hollows of all sizes with thin curving walls between
@pixel(units=5, out="h")
def pit(x, y):
    h = 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 5, gy % 5
            dx = x - gx - 0.5 - 0.7 * (rnd(a, b, 83) - 0.5)
            dy = y - gy - 0.5 - 0.7 * (rnd(a, b, 84) - 0.5)
            q, w = rnd(a, b, 85), rnd(a, b, 86)
            t = 0.0 + 6.283 * (rnd(a, b, 87) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 5
            s = 0.36 + 0.36 * q
            e = hypot(u / s, v / (s * (0.68 + 0.3 * w))) + 0.07 * noise(x, y, 0.4, 0.4, 81)
            k = smoothstep(e, 1.02, 0.55)
            h = max(h, k * (0.6 + 0.4 * w))
    return h
@pixel(units=13, out="h")
def small(x, y):
    h = 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 13, gy % 13
            dx = x - gx - 0.5 - 0.75 * (rnd(a, b, 87) - 0.5)
            dy = y - gy - 0.5 - 0.75 * (rnd(a, b, 88) - 0.5)
            q, w = rnd(a, b, 89), rnd(a, b, 90)
            t = 0.0 + 6.283 * (rnd(a, b, 91) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 13
            s = 0.3 + 0.4 * q
            e = hypot(u / s, v / (s * (0.7 + 0.3 * w))) + 0.05 * noise(x, y, 0.25, 0.25, 82)
            h = max(h, smoothstep(e, 1.02, 0.5) * (0.5 + 0.5 * w) * smoothstep(rnd(a, b, 80), 0.2, 0.25))
    return h
eaten = 0.6        # depth of the hollows
a, b = pit(), small()
reg  = fbm(freq=3, octaves=3, gain=0.4, seed=91).smoothstep(0.4, 0.6)
hol  = max(a.h, 0.55 * b.h * (0.35 + 0.65 * reg))
lam  = warp(waves(shape="sine", freq=(1, 19)), amount=0.05, freq=3, octaves=4, seed=92)
lam2 = aniso_noise(scale=(3, 90), octaves=3, gain=0.6, seed=93)
d    = fine_detail(size=0.02, specks=0.45, pits=0.5, seed=94)
st   = ramp(0.55 * lam + 0.45 * lam2, [(0.1, "#a86d3e"), (0.4, "#c58d56"), (0.65, "#d8ab74"), (0.9, "#b9794a")]) * (0.55 + 0.9 * d.tone)
st   = mix(mix(st, "#e2cfae", hol.smoothstep(0.3, 0.8) * 0.45), "#6d5a49", (0.12 - hol).smoothstep(0, 0.1) * fbm(freq=9, octaves=7, gain=0.66, seed=95).smoothstep(0.45, 0.6) * 0.7)
material(relief=0.13, tile_size=1.6, base=surface(albedo=st, roughness=0.94, height=1 - (0.3 + 0.8 * eaten) * hol + 0.06 * lam + 0.05 * lam2 + 0.05 * d.height))
