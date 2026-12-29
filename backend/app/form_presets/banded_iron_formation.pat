# Banded iron formation, 50 cm across: dead straight layers of red jasper, steel-grey hematite and black chert, thick and hair-thin by turns

steel = 0.6        # share of shining hematite layers
@pixel(units=40, out="kind thin tone")
def layers_(x, y):
    t = y + 0.5 * fbm(x, y, 14, 14, 201, 3) + 0.12 * fbm(x, y, 2, 2, 202, 3)
    s = t + 0.45 * sin(6.2832 * t / 5) + 0.3 * sin(6.2832 * t / 8 + 1)
    k = (floor(s) + 80) % 40
    f = s - floor(s)
    return rnd(k, 0, 203), min(f, 1 - f), 0.5 + 0.5 * noise(x, s * 6, 9, 1, 204) 
b = layers_()
d = fine_detail(size=0.02, specks=0.45, pits=0.06, seed=205)
flick = fbm(freq=90, octaves=4, gain=0.8, seed=206)
iron = (b.kind < 0.2 + 0.35 * steel) * 1.0
red = ramp(b.kind, [(0, "#8e3426"), (0.62, "#a5402c"), (0.74, "#6e231d"), (0.86, "#c07a4a"), (0.94, "#2b2526")], interpolation="constant")
stone = mix(red * (0.75 + 0.45 * b.tone), mix("#6d7075", "#a6a9ad", 0.5 * b.tone + 0.5 * flick), iron) * (0.65 + 0.7 * d.tone)
material(relief=0.001, tile_size=0.5, base=surface(albedo=stone, metallic=iron, roughness=mix(0.16 + 0.1 * d.tone, 0.3 + 0.12 * flick, iron), height=0.5 + 0.1 * d.height + 0.08 * iron - 0.1 * (0.04 - b.thin).smoothstep(0, 0.04)))
