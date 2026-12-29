# Woven damask, 50 cm across: satin stripes and columns of lozenges, shiny satin figure on a dull ground
shine = 0.6        # contrast between figure and ground
@pixel(units=8, out="fig")
def stripes(x, y):
    a, i = x - floor(x / 2) * 2, floor(x / 2)
    if a < 1:
        return (a > 0.08) * (a < 0.92) * (0.5 + 0.5 * ((floor(a * 16) + floor(y * 16)) % 2))
    p, q = a - 1.5, y - floor(y) - 0.5
    d = abs(p) + abs(q) * 0.8
    return smoothstep(0.36 - d, 0, 0.02) * (abs(d - 0.2) > 0.035)
fig  = stripes().fig
a    = aniso_noise(scale=(30, 512), octaves=3, gain=0.8, seed=34)
b    = aniso_noise(scale=(512, 30), octaves=3, gain=0.8, seed=35)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=36)
col  = mix("#a9a9a6" * (0.75 + 0.4 * a), "#cfcecb" * (0.75 + 0.4 * b), fig)
material(relief=0.002, tile_size=0.5, base=surface(albedo=col, roughness=(0.72 - 0.42 * shine * fig + 0.12 * a + 0.08 * soft).clamp(), height=0.3 + 0.35 * fig + 0.2 * mix(a, b, fig)))
