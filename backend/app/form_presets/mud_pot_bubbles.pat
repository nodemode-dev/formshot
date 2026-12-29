# Boiling mud pot, 1 m across: grey volcanic slurry with rising bubbles, burst rings, thrown blobs and slow spreading circles
@pixel(units=4, out="h")
def pot(x, y):
    h = 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 4, gy % 4
            dx = x - gx - 0.5 - 0.75 * (rnd(a, b, 163) - 0.5)
            dy = y - gy - 0.5 - 0.75 * (rnd(a, b, 164) - 0.5)
            q, w = rnd(a, b, 165), rnd(a, b, 166)
            t = 0.0 + 6.283 * (rnd(a, b, 167) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 4
            rad = 0.2 + 0.26 * q
            e = r / rad
            if w < 0.4:
                z = sqrt(max(0, 1 - e * e)) * 0.7 * rad / 0.4
                h += z
                h += 0.09 * smoothstep(abs(e - 1.18), 0.2, 0)
            elif w < 0.8:
                f = smoothstep(e, 2.1, 0.7) * 0.5
                h += 0.24 * f * cos(6.2832 * 1.7 * (e + 0.12 * noise(x, y, 0.3, 0.3, 161))) * smoothstep(e, 0, 0.35)
                h += 0.4 * smoothstep(e, 0.34, 0.05) * (0.4 + w)
            else:
                n = noise(u / (r + 0.01), v / (r + 0.01), 0.35, 0.35, 162 + a)
                h += 0.4 * smoothstep(abs(e - 0.75 - 0.12 * n), 0.24, 0.02) * (0.8 + 0.5 * n) - 0.4 * smoothstep(e, 0.7, 0.4)
    return h
p    = pot()
thick = 0.5        # how stiff the mud is
soft = fbm(freq=5, octaves=5, gain=0.5, seed=171)
fold = warp(fbm(freq=8, octaves=3, gain=0.4, mode="ridged", seed=172), amount=0.06, freq=4, octaves=3, seed=173)
blob = scatter(count=170, size=0.014, scale=(0.2, 1), softness=1, rough=0.4, seed=174)
gr   = fbm(freq=100, octaves=4, gain=0.8, seed=175)
h    = 0.4 + p.h + 0.16 * soft + 0.12 * thick * fold + 0.14 * blob.height + 0.006 * gr
mud  = ramp(soft + 0.3 * p.h, [(0.25, "#7e7c79"), (0.5, "#97948f"), (0.8, "#b5b1a9")]) * (0.85 + 0.25 * gr)
mud  = mix(mud, "#a08878", (fbm(freq=4, octaves=7, gain=0.62, seed=176) - 0.55).smoothstep(0, 0.12) * 0.5)
material(relief=0.085, tile_size=1, base=surface(albedo=mud, roughness=0.16 + 0.3 * soft.smoothstep(0.4, 0.7) + 0.15 * thick, height=h))
