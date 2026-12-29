# Blue nitrate patina, 50 cm across: bronze stippled hot with copper nitrate, sky blue and white-green clouds in fine spatter over warm brown
blue = 0.55        # how much blue
soft = fbm(freq=3, octaves=8, gain=0.66, seed=31)
a    = scatter(count=5000, density=soft.smoothstep(0.35, 0.62), size=0.007, scale=(0.15, 1), profile="flat", rough=0.8, outline="natural", seed=38)
b    = scatter(count=9000, size=0.003, scale=(0.2, 1), profile="flat", rough=0.8, outline="natural", seed=45)
c    = colonies(density=soft.smoothstep(0.3, 0.6), size=0.17, amount=0.3 + 0.7 * blue, lobes=0.6, edge=0.9, feather=0.5, porosity=0.35, seed=52)
r    = tile_random(a.id, seed=59).value
d    = fine_detail(size=0.02, specks=0.4, pits=0.25, seed=66)
on   = max(c.mask, 0.8 * a.height * blue * 1.4).clamp()
sky  = palette(colors=["#6fb3c4", "#8fc7cd", "#4e96ac", "#b7dad0", "#79b7a8"], size=0.1, seed=73) * (0.65 + 0.65 * d.tone)
brown = mix("#573823", "#87603f", 0.5 * d.tone + 0.5 * soft)
run  = trickle((c.mask * soft).threshold(0.45), length=0.14, spacing=0.01, chance=0.35, width=0.004, seed=80)
material(relief=0.004, tile_size=0.5, base=surface(albedo=mix(mix(mix(brown, "#2f6a78", b.height * 0.5), sky, on), "#dcebe0", (0.6 * run.out + 0.5 * a.height * r).clamp()), metallic=0, roughness=0.4 + 0.12 * d.tone + 0.3 * on, height=0.5 + 0.12 * on + 0.08 * a.height + 0.12 * d.height))
