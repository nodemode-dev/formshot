# Red cabbage, cut through, 16 cm across: tight folds of purple leaves with white edges and thick white ribs, crinkled layers
white_ = 0.5       # share of white
depth = 0.5        # depth of the relief
@pixel(units=1, out="v big")
def folds(x, y):
    g = 0.55 * fbm(x, y, 0.42, 0.34, 101, 3, 0.5) + 0.1 * noise(x, y, 0.09, 0.09, 109)
    f = noise(x, y, 0.3, 0.3, 120)
    return y * 9 + 5.5 * g + 0.6 * f, f
f    = folds()
@pixel(units=1, out="leaf id thick")
def leaves(x, y):
    v = f.v
    k = floor(v)
    a = v - k - 0.5
    th = 0.3 + 0.16 * noise(x, y, 0.16, 0.16, 5 + (k % 9)) * 1.6
    return smoothstep(th - abs(a), 0, 0.1), 1 + k % 9, clamp(th - 0.24, 0, 1)
l    = leaves()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=127)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=136)
core = l.leaf.smoothstep(0.5, 1)
wh   = (core * (0.15 + 1.1 * white_ * (0.4 + 3 * l.thick)) * (0.7 + 0.6 * soft)).clamp()
purp = ramp(0.5 * soft + 0.3 * fine + 0.3 * l.leaf, [(0.1, "#3d1638"), (0.45, "#6b2560"), (0.85, "#a2508f")])
material(relief=0.02, tile_size=0.16, base=surface(albedo=mix(mix(purp, "#efe6ea", wh), "#2a1128", l.leaf.smoothstep(0.3, 0) * 0.8),
    roughness=0.25 + 0.15 * fine, height=(0.85 * l.leaf + 0.08 * soft + 0.04 * fine) * (0.4 + 1.2 * depth)))
