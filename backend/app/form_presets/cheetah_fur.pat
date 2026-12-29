# Cheetah fur, 40 cm across: small solid round black spots on pale sand, coarse short hair
spots = 0.9        # depth of the spots
@pixel(units=11, out="spot")
def dots(x, y):
    best = 0
    for g in range(9):
        i, j = floor(x) + g % 3 - 1, floor(y) + floor(g / 3) - 1
        u, v = i % 11, j % 11
        dx, dy = x - i - 0.5 - 0.55 * (rnd(u, v, 61) - 0.5), y - j - 0.5 - 0.55 * (rnd(u, v, 62) - 0.5)
        th = atan2(dy, dx)
        r = 0.17 + 0.16 * rnd(u, v, 63) + 0.025 * sin(3 * th + 7 * rnd(u, v, 64))
        best = max(best, smoothstep(hypot(dx, dy * 0.85), r + 0.03, r - 0.03))
    return best
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=71) - 0.5, 0.35 * (fbm(freq=4, octaves=3, gain=0.5, seed=72) - 0.5))
hair = warp(aniso_noise(scale=(200, 22), octaves=3, gain=0.75, seed=73), by=flow, amount=0.05)
tuft = warp(aniso_noise(scale=(40, 14), octaves=3, gain=0.6, seed=74), by=flow, amount=0.05)

wide = fbm(freq=2, octaves=4, gain=0.5, seed=77)
mark = warp(dots(), by=vec2(0.15 * (tuft - 0.5), hair - 0.5), amount=0.03)
sand = mix("#e9d2a4", "#cf9f5b", wide.smoothstep(0.3, 0.7))
col  = mix(sand * (0.55 + 0.8 * hair), mix("#2b2725", "#514943", hair), mark * spots)
material(relief=0.012, tile_size=0.4, base=surface(albedo=col, roughness=0.75 + 0.1 * tuft, height=0.6 * hair + 0.4 * tuft))
