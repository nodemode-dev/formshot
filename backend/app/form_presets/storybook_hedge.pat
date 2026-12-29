# Storybook hedge, 1.6 m across: clipped into fat round puffs of tiny leaves, light on their crowns, dark between, pink and white blossoms
@pixel(units=5, out="height id up")
def puffs(x, y):
    best, me, o_up = 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 5, j % 5
            for k in range(2):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 381 + q)), y - j - (0 + 1 * rnd(a0, b0, 382 + q))
                an = 6.2832 * rnd(a0, b0, 383 + q)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 384 + q)
                sz = 0.62 + 0.3 * lf
                dd = hypot(px, py) + 0.05 * noise(x, y, 0.3, 0.3, 384)
                e = sz - dd
                hh = 0.2 + 0.25 * rnd(a0, b0, 385 + q) + 0.55 * sqrt(max(1 - (dd / sz) ** 2, 0))
                up = 0.5 - 0.5 * (py + 0.5 * px) / sz
                if e > 0 and hh > best:
                    best, me, o_up = hh, 1 + a0 + 5 * b0 + 25 * k, up
    return best, me, o_up
bloom = 0.4        # number of blossoms
s    = puffs()
lv   = scatter(count=5200, shape="leaf", size=0.017, scale=(0.6, 1), aspect=0.5, evenness=0.3, value=(0.3, 1), outline="clean", seed=386)
r    = tile_random(lv.id, seed=387).value
brush = warp(fbm(freq=8, octaves=3, gain=0.45, seed=388), amount=0.03, freq=6, seed=389)
lum  = (0.75 * s.up * s.height + 0.25 * r + 0.25 * (brush - 0.5) + 0.12 * lv.height).clamp()
col  = ramp(lum, [(0.12, "#24513a"), (0.25, "#2f6f3f"), (0.36, "#4a9444"), (0.48, "#74b84a"), (0.6, "#a9d860")], interpolation="constant")
f    = scatter(density=s.height.smoothstep(0.45, 0.8), count=int(10 + 180 * bloom), shape="star", size=0.03, scale=(0.6, 1), evenness=0.5, value=(0.9, 1), profile="flat", outline="clean", seed=389)
fm   = f.height.smoothstep(0.2, 0.4)
eye  = scatter(density=s.height.smoothstep(0.45, 0.8), count=int(10 + 180 * bloom), shape="disc", size=0.009, scale=(0.6, 1), evenness=0.5, value=(0.9, 1), profile="flat", outline="clean", seed=389).height.smoothstep(0.2, 0.4)
pet  = mix("#f09ab8", "#f0e8ea", tile_random(f.id, seed=390).value.smoothstep(0.45, 0.5))
material(relief=0.09, tile_size=1.6, base=surface(albedo=mix(mix(col, pet, fm), "#f0c040", eye), roughness=0.8 - 0.1 * fm, height=0.8 * s.height + 0.12 * lv.height + 0.08 * fm))
