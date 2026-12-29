# Woven damask, 50 cm across: rosettes in a slanting lattice, shiny satin figure on a dull ground
shine = 0.6        # contrast between figure and ground
@pixel(units=6, out="fig")
def rosettes(x, y):
    u, v = x + y, x - y
    i, j = floor(u / 2), floor(v / 2)
    a, b = u - 2 * i - 1, v - 2 * j - 1
    r, t = hypot(a, b), atan2(b, a)
    best = max(0.5 + 0.16 * cos(8 * t) - r, 0.05 - abs(max(abs(a), abs(b)) - 0.92))
    best = max(best, 0.09 - hypot(abs(a) - 0.72, abs(b) - 0.72)) * (1 - 2 * (abs(r - 0.3) < 0.035))
    return smoothstep(best, 0, 0.03)
fig  = rosettes().fig
a    = aniso_noise(scale=(30, 512), octaves=3, gain=0.8, seed=34)
b    = aniso_noise(scale=(512, 30), octaves=3, gain=0.8, seed=35)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=36)
col  = mix("#4d1520" * (0.75 + 0.4 * a), "#b28d45" * (0.75 + 0.4 * b), fig)
material(relief=0.002, tile_size=0.5, base=surface(albedo=col, roughness=(0.72 - 0.42 * shine * fig + 0.12 * a + 0.08 * soft).clamp(), height=0.3 + 0.35 * fig + 0.2 * mix(a, b, fig)))
