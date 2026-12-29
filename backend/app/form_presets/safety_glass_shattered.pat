# Shattered safety glass, 30 cm across: car window broken to small dice that still hang together, white cracks running out from the blow
frost = 0.5        # how white the cracks are
depth = 0.5        # depth of the relief
w    = worley(scale=30, bend=0.12, seed=519)
v    = worley(scale=12, bend=0.15, stretch=1, seed=530)
@pixel(units=1, out="ray core")
def blow(x, y):
    dx, dy = x - 0.42, y - 0.55
    dx -= round(dx)
    dy -= round(dy)
    d, an = hypot(dx, dy), atan2(dy, dx)
    f = an * 3.5 + 0.7 * noise(x, y, 0.2, 0.2, 537)
    r = smoothstep(abs(sin(f)) * d, 0.006, 0.001) * smoothstep(d, 0.48, 0.2)
    c = d * 17 + 0.7 * noise(x, y, 0.1, 0.1, 546)
    k = smoothstep(abs(c - round(c)), 0.12, 0.03) * smoothstep(d, 0.24, 0.12)
    return max(r, k * 0.8), smoothstep(d + 0.012 * noise(x, y, 0.03, 0.03, 554), 0.075, 0.03)
p    = blow()
r    = tile_random(w.id, seed=565).value
cr   = max(w.border.smoothstep(0.07, 0.01), v.border.smoothstep(0.05, 0.01) * 0.8)
white = max(cr * (0.35 + 0.65 * r), p.ray)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=572)
hole = p.core * (r - 0.25).smoothstep(0, 0.05)
material(relief=0.01, tile_size=0.3, base=surface(albedo=mix(mix(mix("#55766f", "#9dbcb3", 0.7 * r + 0.3 * soft), "#eff4f0", (white * (0.45 + frost)).clamp()), "#232a29", hole),
    roughness=0.08 + 0.4 * white, height=(0.5 + 0.2 * r + 0.12 * w.border.smoothstep(0, 0.15) - 0.25 * white - 0.45 * hole) * (0.4 + 1.2 * depth)))
