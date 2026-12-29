# Ambrosia maple, 60 cm across: beetle pinholes each trailing a grey-green flame up and down the pale grain
trails= 0.5  # how many beetle trails
@pixel(units=9, out="hole trail")
def beetle(x, y):
    hole, trail = 0, 0
    for m in range(-1, 2):
        for n in range(-2, 3):
            i, j = floor(x) + m, floor(y) + n
            u, v = i % 9, j % 9
            if rnd(u, v, 741) < 0.08 + 0.45 * trails:
                dx, dy = x - i - rnd(u, v, 742) + 0.12 * noise(x, y, 0.8, 2, 746), y - j - rnd(u, v, 743)
                L = 0.8 + 1.1 * rnd(u, v, 744)
                k = abs(dy) / L
                w = (0.12 + 0.2 * rnd(u, v, 745)) * (1 - k)
                if k < 1:
                    trail = max(trail, smoothstep(abs(dx) + 0.06 * fbm(x, y, 0.15, 1.2, 747, 3), w, w * 0.25) * (1 - 0.6 * k))
                hole = max(hole, smoothstep(hypot(dx, dy), 0.045, 0.03))
    return hole, trail
f    = beetle()
w    = wood_grain(ring_scale=5, ring_warp=0.5, ring_strength=0.45, fiber_scale=260, fiber_strength=0.35, knots=0, checks=0.02, direction="y", seed=4033)
soft = fbm(freq=3, octaves=6, gain=0.6, seed=7343)
wood = ramp(w.grain, [(0, "#c7a474"), (0.5, "#dfc296"), (1, "#eedab5")]) * (0.88 + 0.22 * soft)
wood = mix(mix(wood, mix("#4f5240", "#77705a", w.grain), f.trail), "#1f1712", f.hole)
material(relief=0.0009, tile_size=0.6, base=surface(albedo=wood, roughness=0.34 + 0.4 * f.hole + 0.08 * w.grain, height=0.6 + 0.1 * w.height - 0.55 * f.hole))
