# Eggshell lacquer, 8 cm across: rankaku, crushed white shell pressed into black lacquer in tiny crooked pieces, ground flush and polished
gaps = 0.35        # black between the pieces
a    = worley(scale=11, bend=0.15, seed=780)
b    = worley(scale=30, bend=0.12, seed=787)
r, s = tile_random(b.id, seed=794).value, tile_random(a.id, seed=801).value
wa   = a.border.smoothstep(0.02 + 0.07 * gaps, 0.04 + 0.08 * gaps)
wb   = b.border.smoothstep(0.02 + 0.12 * gaps * 0.7, 0.06 + 0.12 * gaps * 0.7)
lost = (r - 0.95).threshold(0)
on   = (wa * wb * (1 - lost)).threshold(0.5)
fine = fbm(freq=100, octaves=4, gain=0.9, seed=808)
shell = mix(mix("#e2d8c4", "#f0ebde", 0.5 * r + 0.5 * fine), "#d9bfa2", (s - 0.7).clamp())
soft = fbm(freq=5, octaves=5, gain=0.5, seed=815)
pin  = scatter(count=2400, size=0.0018, scale=(0.4, 1), softness=1, seed=822).height
material(relief=0.0012, tile_size=0.08, base=surface(albedo=mix(mix("#1f1d1d", "#2d2a29", soft), mix(shell, "#8d8068", pin * 0.5), on), metallic=0, roughness=mix(0.07, 0.17 + 0.1 * fine, on), height=0.5 + 0.12 * on - 0.05 * pin * on + 0.05 * soft))
