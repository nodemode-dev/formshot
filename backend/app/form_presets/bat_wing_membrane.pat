# Bat wing membrane, 15 cm across: thin stretched skin over long finger bones, branching veins, rows of tiny gathers
glow = 0.5         # light through the skin
@pixel(units=1, out="bone sag side")
def fingers(x, y):
    v = x * 3 + 0.35 * sin(6.2832 * y) + 0.12 * noise(x, y, 0.6, 0.6, 731)
    f = v - floor(v)
    d = min(f, 1 - f)
    w = 0.028 + 0.018 * smoothstep(abs(y - floor(y) - 0.5), 0.06, 0.0)
    return sqrt(max(1 - (d / w) ** 2, 0)), sin(3.14159 * f), d
b    = fingers()
v1   = fractures(mode="network", scale=5, width=0.004, width_var=0.7, wiggle=0.9, branches=1, reach=0.2, rough=0.1, seed=732).depth
v2   = fractures(mode="network", scale=13, width=0.0018, width_var=0.6, wiggle=0.9, branches=1, reach=0.08, rough=0.1, seed=733).depth
tuck = warp(aniso_noise(scale=(18, 120), octaves=3, gain=0.7, seed=734), amount=0.04, freq=3, seed=735)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=736)
skin = mix("#54392f", "#a9735a", (0.55 * b.sag * (0.4 + 1.2 * glow) + 0.35 * soft).clamp()) * (0.75 + 0.5 * tuck)
col  = mix(skin, "#4a2320", max(v1, 0.6 * v2) * 0.7)
col  = mix(col, mix("#8a6a55", "#b8947a", tuck), b.bone.smoothstep(0.05, 0.5))
material(relief=0.03, tile_size=0.15, base=surface(albedo=col, roughness=0.48 + 0.15 * tuck, height=0.35 - 0.28 * b.sag + 0.45 * b.bone + 0.1 * v1 + 0.05 * v2 + 0.1 * tuck))
