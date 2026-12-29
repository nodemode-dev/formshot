# Crumpled linen, 50 cm across: washed and never ironed, a net of soft and sharp creases in heavy dove-blue linen with thick and thin yarns
creased = 0.7      # sharpness of the small creases
f    = folded(count=(5, 5), fold=0.0, rumple=0.85, crumple=0.95, stiff=0.3, uneven=0.7, seed=718)
c2   = scratches(count=230, length=(0.05, 0.2), width=0.011, width_var=0.6, angle_spread=360, curve=0.7, profile="round", seed=873)
@pixel(units=150, out="t side")
def pl(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    if (i + j) % 2 == 0:
        return sqrt(max(1 - (a / 0.55) ** 2, 0)), 0
    return sqrt(max(1 - (b / 0.55) ** 2, 0)), 1
w    = pl()
gx, gy = aniso_noise(scale=(300, 50), octaves=3, gain=0.8, seed=200), aniso_noise(scale=(50, 300), octaves=3, gain=0.8, seed=255)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=153)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=361)
yarn = 0.45 * gx + 0.45 * gy + 0.1 * fine
slub = max(aniso_noise(scale=(7, 150), octaves=3, gain=0.6, seed=784), aniso_noise(scale=(150, 7), octaves=3, gain=0.6, seed=223)).smoothstep(0.58, 0.85)
body = mix("#6d8094", "#aebdc9", (0.5 * yarn + 0.25 * w.t + 0.25 * slub).clamp()) * (0.82 + 0.18 * f.height + 0.16 * soft)
body = mix(body, "#c6d0d6", (0.5 * f.crease + 0.35 * c2).clamp() * creased * 0.6)
material(relief=0.04, tile_size=0.5, base=surface(albedo=body, roughness=0.88, height=0.8 * f.height + 0.14 * creased * c2 + 0.02 * w.t + 0.015 * slub))
