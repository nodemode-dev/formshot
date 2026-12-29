# Mud trodden by cattle, 2 m across: gateway mud punched into deep hoof holes with squeezed rims, brown water standing in many
@pixel(units=5, out="pit rim")
def hoof(x, y):
    pit, rim = 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 5, gy % 5
            dx = x - gx - 0.5 - 0.95 * (rnd(a, b, 313) - 0.5)
            dy = y - gy - 0.5 - 0.95 * (rnd(a, b, 314) - 0.5)
            q, w = rnd(a, b, 315), rnd(a, b, 316)
            t = 0.0 + 6.283 * (rnd(a, b, 317) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 5
            L = 0.27 + 0.1 * q
            c = hypot(u * 1.35, v * 0.95) + 0.07 * fbm(x, y, 0.3, 0.3, 311)
            two = smoothstep(abs(u), 0.02, 0.07) + smoothstep(v, 0.05, -0.12)
            z = smoothstep(c, L, L * 0.6) * (0.55 + 0.45 * min(two, 1)) * (0.5 + 0.5 * w)
            pit = max(pit, z)
            rim = max(rim, smoothstep(c, L * 1.8, L * 1.12) * smoothstep(c, L * 0.8, L * 1.08) * smoothstep(noise(x, y, 0.3, 0.3, 310), -0.5, 0.4))
    return pit, rim
h_   = hoof()
water = 0.45       # water level in the holes
lump = fbm(freq=9, octaves=7, gain=0.62, seed=321)
d    = fine_detail(size=0.02, specks=0.35, pits=0.4, seed=322)
h    = 0.55 + 0.25 * lump - 0.6 * h_.pit + 0.24 * h_.rim * (1 - h_.pit) * (0.4 + lump) + 0.05 * d.height
lev  = 0.2 + 0.42 * water
wet  = (lev - h).smoothstep(-0.015, 0.015)
st   = scratches(count=120, length=(0.02, 0.09), width=0.0035, angle_spread=180, curve=0.4, profile="round", seed=323).smoothstep(0.3, 0.6) * (1 - wet)
mud  = palette(colors=[(0, "#54412e"), (0.5, "#6b543d"), (0.8, "#80684e"), (1, "#433323")], size=0.12, seed=324) * (0.55 + 0.9 * d.tone)
col  = mix(mix(mud, "#a89066", st * 0.7), mix("#5a4630", "#6e5a42", lump), wet)
material(relief=0.055, tile_size=2, base=surface(albedo=col, roughness=mix(0.35 + 0.5 * h, 0.04, wet), height=max(h, lev)))
