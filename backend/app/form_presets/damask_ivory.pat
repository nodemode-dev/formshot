# Woven damask, 50 cm across: climbing vines with leaves and buds, shiny satin figure on a dull ground
shine = 0.6        # contrast between figure and ground
@pixel(units=4, out="fig")
def vines(x, y):
    i = floor(x)
    s = 0.24 * sin(6.2832 * y / 2 + 3.1416 * (i % 2))
    a = x - i - 0.5 - s
    best = 0.022 - abs(a)
    k = floor(y * 2)
    f = y * 2 - k - 0.5
    side = 1 - 2 * (k % 2)
    p = a * side
    u, w = p * 0.77 + f * 0.32, f * 0.42 - p * 0.64
    if u > 0 and u < 0.34:
        best = max(best, 0.1 * sin(3.1416 * u / 0.34) - abs(w))
    best = max(best, 0.055 - hypot(p + 0.2, f * 0.5 + 0.1))
    return smoothstep(best, 0, 0.012)
fig  = vines().fig
a    = aniso_noise(scale=(30, 512), octaves=3, gain=0.8, seed=34)
b    = aniso_noise(scale=(512, 30), octaves=3, gain=0.8, seed=35)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=36)
col  = mix("#d5cab3" * (0.75 + 0.4 * a), "#ebe3d2" * (0.75 + 0.4 * b), fig)
material(relief=0.002, tile_size=0.5, base=surface(albedo=col, roughness=(0.72 - 0.42 * shine * fig + 0.12 * a + 0.08 * soft).clamp(), height=0.3 + 0.35 * fig + 0.2 * mix(a, b, fig)))
