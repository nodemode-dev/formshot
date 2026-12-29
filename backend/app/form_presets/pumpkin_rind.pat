# Pumpkin rind, 30 cm across: deep ribs, waxy orange with fine net cracks, corky scars, greenish hollows
@pixel(units=5, out="rib")
def ribs(x, y):
    a = x + 0.05 * noise(x, y, 1.5, 3, 2)
    return abs(sin(3.14159 * a)) ** 0.55
rib  = ribs()
wax  = 0.5         # waxy shine
soft = fbm(freq=5, octaves=7, gain=0.62, seed=1)
net  = fractures(mode="network", scale=26, width=0.0013, wiggle=0.6, branches=0.6, seed=3).depth
cork = colonies(size=0.05, levels=3, amount=0.05, stretch=2, direction="y", edge=0.8, lobes=0.7, seed=4)
pore = scatter(count=2200, size=0.0024, scale=(0.4, 1), softness=1, seed=5)
fine = fbm(freq=80, octaves=4, gain=0.8, seed=6)
col  = ramp(0.55 * rib + 0.35 * soft + 0.12 * fine, [(0.15, "#8a5a1a"), (0.4, "#cf6d14"), (0.7, "#ea8a24"), (1, "#f5b052")])
col  = mix(mix(col, "#a08a52", cork.mask * 0.8), "#8f4c10", max(net.smoothstep(0.3, 0.7) * 0.4, pore.height * 0.35))
material(relief=0.085, tile_size=0.3, base=surface(albedo=col, roughness=0.42 - 0.2 * wax + 0.12 * fine + 0.3 * cork.mask, height=0.9 * rib + 0.05 * soft + 0.02 * cork.mask - 0.015 * pore.height - 0.01 * net))
