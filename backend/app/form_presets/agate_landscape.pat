# Landscape agate, 10 cm across: a small world in the stone: misty hill behind hill, dark tree lines along the crests, a pale sky

trees_ = 0.6       # how tall the tree lines stand
@pixel(units=8, out="hill deep tree")
def land(x, y, k):
    hl, dp, tr = 0, 9, 0
    for q in range(5):
        base_ = 8 * (q + 0.5) / 5 - 0.4
        c = base_ + 0.55 * noise(x, q * 2.0, 3.2, 1, 2181) + 0.16 * noise(x, q * 2.0, 0.9, 1, 2182) + 0.05 * noise(x, y, 0.4, 0.4, 2183)
        e = y - c
        e -= 8 * round((e - 3.4) / 8)
        frond = 0.5 + 0.5 * noise(x, q * 3.1, 0.09, 1, 2184)
        grove = smoothstep(noise(x, q * 5.0, 1.1, 1, 2185), -0.15, 0.35)
        up = 0.62 * k * grove * (0.3 + frond) * (0.6 + 0.4 * noise(x, y, 0.07, 0.07, 2186))
        if e >= 0 and e < dp:
            hl, dp, tr = q + 1, e, 0
        elif e < 0 and e > -up:
            hl, dp, tr = q + 1, 0, 1
            break
    return hl, dp, tr
l = land(k=trees_)
d = fine_detail(size=0.015, specks=0.2, pits=0.03, seed=2191)
own = tile_random(l.hill, seed=2192).value
haze = fbm(freq=4, octaves=6, gain=0.55, seed=2193)
stripe = warp(aniso_noise(scale=(2, 60), octaves=3, seed=2194), amount=0.03, freq=3, seed=2195)
t = (0.62 * l.deep + 0.2 * (haze - 0.5) + 0.25 * (stripe - 0.5)).clamp()
hill = ramp(t, [(0, "#7d5f42"), (0.15, "#a98a62"), (0.4, "#cdb992"), (0.7, "#e2dac8"), (1, "#c2cdd2")])
hill = mix(hill, "#a8553a", 0.4 * (own > 0.6) * (0.4 - t).clamp() * 2)
stone = mix(hill, mix("#28281f", "#4d4a30", d.tint), 0.92 * l.tree) * (0.76 + 0.48 * d.tone)
material(relief=0.0004, tile_size=0.1, base=surface(albedo=stone, roughness=0.07 + 0.06 * d.tone, height=0.5 + 0.06 * d.height))
