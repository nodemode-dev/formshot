# Charoite, 12 cm across: violet swirls of fine fibres flowing in fans and whirlpools, white silk among them, black needles and orange spots

silk_ = 0.5        # white silk in the violet
@pixel(units=4, out="t s")
def whirl(x, y):
    a, b = x + 0.75 * noise(x, y, 1.4, 1.4, 3041), y + 0.75 * noise(x, y, 1.4, 1.4, 3042)
    a, b = a + 0.4 * noise(a, b, 0.7, 0.7, 3043), b + 0.4 * noise(a, b, 0.7, 0.7, 3044)
    return b + 0.35 * noise(a, b, 0.9, 0.9, 3045), a
w = whirl()
@pixel(units=4, out="broad thin")
def fibre_(x, y, t, s):
    return noise(s, t, 1.4, 0.22, 3046), noise(s, t, 0.9, 0.035, 3047) + 0.6 * noise(s, t, 0.5, 0.016, 3048)
f = fibre_(w.t, w.s)
d = fine_detail(size=0.012, specks=0.2, pits=0.03, seed=3049)
cloud = fbm(freq=4, octaves=6, gain=0.55, seed=3050)
v = 0.46 + 0.4 * f.broad + 0.24 * f.thin
stone = ramp(v, [(0.08, "#34205a"), (0.3, "#5d3d92"), (0.5, "#8761b8"), (0.7, "#b497d4"), (0.92, "#e4d8ea")])
stone = mix(stone, "#ece4ec", silk_ * 1.2 * ((f.broad + 0.4 * f.thin) * cloud * 2 - 0.35).smoothstep(0, 0.35))
needle = scatter(density=cloud.smoothstep(0.5, 0.62), count=160, shape="line", size=0.035, scale=(0.3, 1), aspect=0.09, seed=3051)
spot = colonies(density=cloud.smoothstep(0.4, 0.3), size=0.03, amount=0.14, seed=3052)
stone = mix(mix(stone, "#231f26", 0.85 * (needle > 0.4)), "#c98a3c", 0.85 * spot.mask) * (0.84 + 0.32 * d.tone)
material(relief=0.0004, tile_size=0.12, base=surface(albedo=stone, roughness=0.1 + 0.06 * d.tone, height=0.5 + 0.06 * d.height))
