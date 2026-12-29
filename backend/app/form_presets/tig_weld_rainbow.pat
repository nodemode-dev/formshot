# TIG weld beads, 10 cm across: stacked-dime weld ripples across brushed stainless, straw, violet and blue heat bands on both sides
heat = 0.5         # width of the colour bands
@pixel(units=4, out="height bead dist")
def form(x, y):
    best, b, dd = 0, 0, 9
    for k in range(3):
        c = 2 * floor(y / 2) - 1 + 2 * k
        cc = c + 0.07 * noise(x, c, 1.5, 9, 50)
        v = (y - cc) / 0.27
        d = max(abs(y - cc) - 0.27, 0)
        dd = min(dd, d)
        if abs(v) < 1:
            t = x * 6 + 0.75 * v * v * 1.0 + 0.1 * noise(x, y, 0.4, 0.4, 57)
            f = fract(t)
            best = sqrt(1 - v * v) * (0.8 + 0.2 * f ** 0.6)
            b = 1
    return best, b, dd
m    = form()
hair = aniso_noise(scale=(380, 5), octaves=3, gain=0.8, seed=64)
soft = fbm(freq=7, octaves=6, gain=0.6, seed=71)
v    = (1 - m.dist / (0.35 + 0.8 * heat) + 0.12 * (soft - 0.5)).clamp()
tint = ramp(v, [(0.05, "#cfd0cf"), (0.25, "#e2cf9b"), (0.4, "#c99a72"), (0.52, "#ab7ba4"), (0.64, "#7a8bd0"), (0.8, "#8fbad6"), (0.95, "#b5b6b2")])
bead = ramp((soft + 0.2 * m.height).fract(), ["#d9d9d6", "#e2cb9c", "#c7a3b2", "#a9b6d6", "#dcdcd8"])
material(relief=0.05, tile_size=0.1, base=surface(albedo=mix(tint * (0.9 + 0.15 * hair), bead, m.bead), metallic=1, roughness=mix(0.2 + 0.18 * hair, 0.14 + 0.08 * soft, m.bead), height=m.height + 0.01 * hair - 0.08 * (0.05 - m.dist).smoothstep(0, 0.05) * (1 - m.bead)))
