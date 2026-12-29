# Sports turf, 30 cm across: flat plastic blades in two greens and straw thatch, black rubber crumb between
crumb = 0.5        # rubber crumb showing
p    = pile(count=34, kind="cut", lean=0.6, stray=0.9, clump=0.3, splay=0.8, fibres=8, twist=0.2, uneven=0.6, seed=1)
r    = tile_random(p.id, seed=2).value
hue  = ramp(r, [(0, "#2f6a2b"), (0.45, "#4c8a37"), (0.8, "#7da24a"), (0.93, "#a89a5a")], interpolation="constant")
blade = hue * (0.45 + 0.85 * p.tone)
bits = worley(scale=60, bend=0.4, seed=3)
rub  = mix("#17181a", "#36383b", tile_random(bits.id, seed=4).value)
low  = (p.gap + 0.5 * (crumb - 0.5)).smoothstep(0.35, 0.65)
material(relief=0.028, tile_size=0.3, base=surface(albedo=mix(blade, rub, low), roughness=mix(0.48, 0.85, low), height=mix(p.height, 0.14 * bits.border.smoothstep(0, 0.3), low)))
