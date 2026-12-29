# Ogee ikat silk, 80 cm across: large pointed ovals like almonds with rings inside and hooks between, feathered edges, magenta, yellow, white and green silk velvet
bleed = 0.5        # how far the dye has run
jit  = aniso_noise(scale=(300, 3), octaves=3, gain=0.8, seed=603) - 0.5
@pixel(units=2, out="d q")
def fig(x, y):
    v = y + 0.22 * bleed * jit(x, y)
    best, who = 9, 0
    for k in range(2):
        px, py = x - 0.5 - k, v - 0.5 - k
        px, py = px - 2 * round(px / 2), py - 2 * round(py / 2)
        w_ = 0.62 * (0.5 + 0.5 * cos(3.1416 * min(abs(py) / 0.98, 1))) ** 0.8 + 0.001
        d = abs(px) / w_
        if abs(py) < 0.98 and d < best:
            best, who = d, k
    hook = 0
    if best > 1.05:
        a = abs(x - round(x))
        hook = (abs(a - 0.13) < 0.05 and abs(v * 4 - floor(v * 4) - 0.5) < 0.3)
    return min(best, 2) / 2, who + 4 * hook
f    = fig()
fx   = aniso_noise(scale=(400, 30), octaves=3, gain=0.8, seed=196)
rib  = waves(shape="sine", freq=(0, 64))
grain = fbm(freq=128, octaves=4, gain=1.0, seed=146)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=470)
one  = ramp(f.d, [(0, "#f3ecdc"), (0.1, "#2f8a63"), (0.2, "#f2c33f"), (0.31, "#f3ecdc"), (0.36, "#c92a6a"), (0.5, "#f3ecdc"), (0.56, "#4b2a5e")], interpolation="constant")
two  = ramp(f.d, [(0, "#c92a6a"), (0.12, "#f3ecdc"), (0.2, "#2c6f9e"), (0.34, "#f2c33f"), (0.43, "#2f8a63"), (0.5, "#f3ecdc"), (0.56, "#4b2a5e")], interpolation="constant")
dye  = mix(mix(one, two, (f.q % 4).clamp()), "#f2c33f", f.q.smoothstep(3.4, 3.6))
material(relief=0.002, tile_size=0.8, base=surface(albedo=dye * (0.72 + 0.3 * fx + 0.14 * rib + 0.12 * grain), roughness=0.42 + 0.2 * fx + 0.1 * grain, height=0.35 * rib + 0.25 * fx + 0.3 * soft + 0.1 * grain))
