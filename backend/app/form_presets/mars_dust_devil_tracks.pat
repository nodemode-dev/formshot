# Dust devil tracks, 900 m across: dark looping scribbles left by whirlwinds over rippled butterscotch dunes on the red planet
@pixel(units=1, out="trk edge")
def loops(x, y):
    t, e = 1, 0
    for k in range(15):
        fam = k % 3
        i, j = ((1, 1) if fam == 0 else ((2, 1) if fam == 1 else (0, 1)))
        L = hypot(i, j)
        s = (j * x - i * y) / L
        p = i * x + j * y + rnd(k, 1, 321) + 0.16 * noise(x, y, 0.3, 0.3, 322 + k) + 0.05 * noise(x, y, 0.09, 0.09, 342 + k)
        d = abs(p - round(p)) / L
        w = 0.006 + 0.014 * rnd(k, 2, 321)
        live = smoothstep(noise(x, y, 0.45, 0.45, 362 + k), -0.25, 0.05)
        t *= 1 - 0.55 * live * smoothstep(d, w, w * 0.7) * (0.75 + 0.25 * cos(d / w * 9))
        e = max(e, live * smoothstep(abs(d - w), w * 0.3, 0))
    return t, e
dark = 0.6         # darkness of the tracks
s    = loops()
rip  = warp(waves(shape="saw", freq=(29, 11)), amount=0.05, freq=5, octaves=3, seed=381)
soft = fbm(freq=4, octaves=6, gain=0.58, seed=382)
dun  = warp(waves(shape="sine", freq=(4, 2)), amount=0.12, freq=3, octaves=3, seed=383)
fine = fbm(freq=90, octaves=5, gain=0.92, seed=384)
rk   = scatter(density=(0.5 - dun).clamp(), count=800, size=0.003, scale=(0.3, 1), rough=0.8, seed=385).height
gr   = ramp(0.5 * soft + 0.3 * dun + 0.2 * fine, [(0.25, "#b0724a"), (0.5, "#c98f64"), (0.75, "#dcae86")]) * (0.95 + 0.08 * rip)
col  = mix(gr, "#5e4238", ((1 - s.trk) * (0.4 + 0.9 * dark)).clamp())
material(relief=0.02, tile_size=900, base=surface(albedo=mix(col, "#6b5248", rk.smoothstep(0.2, 0.5) * 0.7), roughness=0.94, height=0.3 * dun + 0.035 * rip + 0.2 * soft + 0.08 * rk + 0.02 * fine))
