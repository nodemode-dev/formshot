# Native copper, 15 cm across: raw copper sheet and branches creeping through dark rock, salmon bright on the crests, brown and green in the hollows

copper = 0.55      # how much copper there is
grow = warp(fbm(freq=3, octaves=4, gain=0.45, mode="ridged", seed=3581), amount=0.06, freq=5, octaves=3, seed=3582)
twig = warp(fbm(freq=7, octaves=3, gain=0.45, mode="ridged", seed=3583), amount=0.02, freq=20, octaves=3, seed=3584)
lump = worley(scale=26, bend=0.4, seed=3585)
g = max(grow, 0.85 * twig) + 0.14 * (1 - lump.f1) - 1.09 + 0.55 * copper
on = g.smoothstep(0, 0.025)
body = g.smoothstep(0, 0.35)
hammer_ = fbm(freq=22, octaves=7, gain=0.68, seed=3586)
d = fine_detail(size=0.02, specks=0.45, pits=0.2, seed=3587)
high = 0.25 + 0.12 * hammer_ + on * (0.2 + 0.45 * body + 0.14 * (1 - lump.f1))
c = curvature(high, radius=0.012, strength=30)
bright = mix("#b8683f", "#f0b48c", (0.7 * c.convex + 0.4 * hammer_).clamp())
green = colonies(density=(1 - c.convex) * on, size=0.03, amount=0.22, follow=0.7, seed=3588).mask * on
metal_ = on * (1 - green)
rock_ = mix("#3c3a38", "#66605a", hammer_)
stone = mix(rock_ * (0.62 + 0.76 * d.tone), mix(bright, "#a0603f", (0.5 * c.concave).clamp()), on)
stone = mix(stone, "#5f9d80", green * 0.9)
material(relief=0.035, tile_size=0.15, base=surface(albedo=stone, roughness=mix(0.85, 0.3 + 0.15 * hammer_, metal_) + 0.06 * d.tone, height=high + 0.03 * d.height, metallic=metal_))
