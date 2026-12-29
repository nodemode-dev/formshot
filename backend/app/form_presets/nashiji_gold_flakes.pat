# Pear-skin lacquer, 6 cm across: nashiji, curled gold flakes sunk at every depth in amber lacquer, bright on top, honey-dark below
depth = 0.5        # how deep the lacquer lies
a    = scatter(count=1500, shape="chip", size=0.011, scale=(0.3, 1), value=(0.4, 1), profile="flat", rough=0.8, seed=110)
b    = scatter(count=2600, shape="chip", size=0.01, scale=(0.3, 1), value=(0.2, 1), profile="flat", rough=0.8, seed=117)
ra, rb = tile_random(a.id, seed=124).value, tile_random(b.id, seed=131).value
cloud = fbm(freq=3, octaves=5, gain=0.55, seed=138).auto_levels()
on   = (a.height.threshold(0.2) * (cloud * 1.3 - ra + 0.15).threshold(0))
low  = b.height.threshold(0.1) * (1 - on)
amber = mix("#5d2a14", "#8f4a1c", cloud)
gold = mix("#e0a83e", "#f8dd90", ra)
sunk = mix(amber, "#c9852f", (0.75 - 0.5 * depth) * (0.4 + 0.6 * rb))
hair = scratches(count=200, length=(0.02, 0.1), width=0.0006, angle_spread=180, curve=0.3, seed=145)
material(relief=0.0008, tile_size=0.06, base=surface(albedo=mix(mix(amber, sunk, low), gold, on), metallic=on, roughness=0.06 + 0.14 * on * ra + 0.08 * hair, height=0.5 + 0.1 * cloud + 0.05 * on - 0.05 * hair))
