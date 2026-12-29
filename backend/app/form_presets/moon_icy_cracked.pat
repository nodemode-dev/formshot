# Cracked ice moon, 1000 m across: cream and pale blue ice crossed by long rusty double ridges, bands and jumbled rafts
rust = 0.6         # brown salt along the cracks
sets = [(1, 2, 0.95), (2, -1, 0.9), (1, -3, 0.8), (3, 1, 0.75), (0, 2, 0.7), (4, 3, 0.55), (-3, 4, 0.5), (5, -2, 0.45), (1, 6, 0.4), (-6, 5, 0.35), (7, 3, 0.3), (2, 9, 0.28)]
@pixel(units=1, out="h red band")
def lines_(x, y):
    h, red, bd = 0, 0, 0
    for k, (i, j, w) in enumerate(sets):
        b = 0.35 * noise(x, y, 0.5, 0.5, 101 + k) + 0.03 * noise(x, y, 0.1, 0.1, 121)
        p = i * x + j * y + rnd(k, 1, 122) + b
        L = hypot(i, j)
        d = abs(p - round(p)) / L / (0.011 * w)
        live = smoothstep(noise(x, y, 0.4, 0.4, 131 + k), -0.35, -0.1) if k > 3 else 1
        z = smoothstep(abs(d - 0.55), 0.42, 0.05) - 0.8 * smoothstep(d, 0.25, 0)
        if d < 1.2:
            h = mix(h, z * w, live * smoothstep(d, 1.1, 0.8))
        red = max(red, live * w * (smoothstep(d, 2.6, 0.5) * 0.7 + smoothstep(d, 0.9, 0.3) * 0.5))
        if k < 2:
            bd = max(bd, smoothstep(d, 4.2, 3.8))
    return h, red, bd
c    = lines_()
raft = worley(scale=40, bend=0.1, metric="manhattan", seed=141)
cha  = (fbm(freq=4, octaves=6, gain=0.6, seed=142) - 0.6).smoothstep(0, 0.05)
q    = tile_random(raft.id, seed=143).value
fine = fbm(freq=80, octaves=5, gain=0.85, seed=144)
soft = fbm(freq=5, octaves=7, gain=0.62, seed=145)
ice  = ramp(0.6 * soft + 0.4 * fine, [(0.3, "#b9c6c9"), (0.5, "#d6d6cc"), (0.7, "#ebe7da")])
ice  = mix(ice, "#c2a283", cha * (0.35 + 0.4 * q))
col  = mix(mix(ice, "#c9b69c", c.band * 0.45), "#8a5134", (c.red * (0.25 + rust) * (0.6 + 0.7 * fine)).clamp())
material(relief=0.016, tile_size=1000, base=surface(albedo=col, roughness=0.55 + 0.25 * fine, height=0.4 + 0.5 * c.h + 0.16 * cha * (q - 0.4 + raft.border.smoothstep(0, 0.1)) + 0.06 * fine + 0.12 * soft))
