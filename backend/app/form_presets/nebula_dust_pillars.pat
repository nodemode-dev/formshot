# Dark dust pillars, 1000 m across: towers of black dust with bright eroded edges rising before golden and blue-green light
glow = 0.6         # brightness of the light behind
@pixel(units=1, out="d rim")
def tower(x, y):
    X = x + 0.05 * noise(x, y, 0.3, 0.4, 451) + 0.025 * fbm(x, y, 0.12, 0.12, 452, 6, 0.6)
    best, v = -9, 0
    for k in range(9):
        c = (k + 0.5 + 0.8 * (rnd(k, 1, 453) - 0.5)) / 9
        top = rnd(k, 2, 453)
        L = 0.4 + 0.45 * rnd(k, 3, 453)
        f = y - top + 0.03 * noise(x, y, 0.1, 0.1, 454)
        f -= floor(f)
        dx = X - c - 0.05 * sin(6.28 * (y + rnd(k, 4, 453)))
        dx -= round(dx)
        if f < L:
            wd = (0.01 + 0.03 * rnd(k, 5, 453)) * smoothstep(f, -0.01, 0.04) * (0.6 + 1.9 * f / L) * smoothstep(f, L, L * 0.75)
            z = wd - abs(dx)
            if z > best:
                best = z
    return best, smoothstep(abs(best - 0.002), 0.006, 0)
t    = tower()
flow = vec2(fbm(freq=3, octaves=5, gain=0.55, seed=461) - 0.5, fbm(freq=3, octaves=5, gain=0.55, seed=462) - 0.5)
st1  = scatter(count=1260, size=0.0022, scale=(0.4, 1), softness=1, outline="clean", rough=0, value=(0.1, 0.7), seed=471)
st2  = scatter(count=63, size=0.005, scale=(0.4, 1), softness=1, outline="clean", rough=0, value=(0.6, 1), seed=472)
sta  = max(st1.height, st2.height).pow(2)
stc  = ramp(tile_random(st2.id, seed=473).value, ["#ffd2a0", "#ffffff", "#a8c8ff"])
bg   = warp(fbm(freq=2, octaves=8, gain=0.55, seed=481), by=flow, amount=0.2)
wis  = warp(aniso_noise(scale=(18, 5), octaves=5, gain=0.6, seed=482), by=flow, amount=0.14)
fine = fbm(freq=18, octaves=7, gain=0.62, seed=483)
in_  = (t.d + 0.02 * (fine - 0.5)).smoothstep(-0.004, 0.012)
back = ramp(bg + 0.25 * (wis - 0.5), [(0.28, "#0a2a3a"), (0.5, "#1f6a78"), (0.68, "#c89a50"), (0.85, "#ffd890")])
edge = t.rim * (0.4 + 0.9 * fine)
em   = back * (1 - in_) * (0.2 + 0.9 * glow) + mix("#000000", "#ffcf90", edge * 0.8) + mix("#000000", "#6a3418", in_ * fine * 0.35) + stc * sta * 1.8 * (1 - in_)
col  = mix(ramp(bg, [(0.25, "#22303a"), (0.5, "#33565e"), (0.75, "#80704e")]), mix("#241f1f", "#4e3a30", fine), in_)
material(relief=0.015, tile_size=1000, base=surface(albedo=col, roughness=0.92, height=0.2 * bg + in_ * (0.35 + 0.35 * fine), emissive=em))
