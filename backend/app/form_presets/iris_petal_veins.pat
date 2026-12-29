# Iris petal, 8 cm across: one falling petal from close by: violet veins forking over pale lilac and gold, a brush of yellow beard down the middle

violet = 0.55      # how dark the violet is
depth = 0.5        # how deep it is, from flat to strong
@pixel(units=6, out="mid vein beard edge2")
def falls(x, y):
    dx = x - 3 + 0.12 * noise(x, y, 3, 3, 3651)
    a = abs(dx)
    k = a * 3.2 + 0.35 * noise(x, y, 1.4, 1.8, 3652) + 0.12 * noise(x, y, 0.4, 0.7, 3653) + 0.35 * sin(6.2832 * y / 6 + a * 0.5)
    g = abs(k - round(k))
    k2 = k * 2 + 0.3 * noise(x, y, 0.7, 1.1, 3654)
    g2 = abs(k2 - round(k2))
    on = smoothstep(noise(x, y, 0.6, 1.2, 3655), -0.35, 0.05)
    v = max(smoothstep(g, 0.17, 0.05), 0.75 * on * smoothstep(g2, 0.2, 0.05))
    return smoothstep(a, 1.5, 0.3), v, smoothstep(a, 0.62, 0.3), smoothstep(a, 1.6, 2.9)
f    = falls()
hair = scratches(count=1500, length=(0.02, 0.06), width=0.004, angle=90, angle_spread=120, curve=0.5, profile="round", rough=0.2, density=f.beard, seed=3656)
c    = worley(scale=110, stretch=2, bend=0.3, seed=3657)
soft = fbm(freq=4, octaves=5, seed=3658)
d    = fine_detail(size=0.02, specks=0.3, pits=0.1, seed=3659)
body = mix(mix("#e6d9b0", "#ddd0e6", (1 - f.mid).smoothstep(0.2, 0.7)), mix("#a58ad0", "#6a49a8", violet), (f.edge2 * (0.6 + 0.6 * soft) * (0.4 + violet)).clamp())
col  = mix(body, mix("#6b3a7a", "#43246f", soft), f.vein * (0.55 + 0.45 * violet)) * (0.82 + 0.2 * c.border.smoothstep(0, 0.4) + 0.12 * d.tone)
col  = mix(col, mix("#d99a1f", "#f0d058", hair), hair.smoothstep(0.05, 0.4))
material(relief=0.03 * (0.5 + depth), tile_size=0.08, base=surface(albedo=col, roughness=0.5 + 0.2 * hair, height=0.3 + 0.18 * soft - 0.12 * f.vein + 0.03 * c.border.smoothstep(0, 0.4) + 0.5 * hair + 0.12 * f.beard))
