# Cabled marble flutes, 90 cm across: column shaft with sharp-edged flutes, their lower part filled with round rods, in warm old marble

filled = 0.5       # how high the rods reach
@pixel(units=8, out="high arris rod")
def flute(x, y, k):
    t = x + 0.01 * noise(x, y, 1, 4, 1401)
    f = (t - floor(t)) * 2 - 1
    fil = 0.84
    a = abs(f) / fil
    hol = 1 - sqrt(max(1 - a * a, 0)) * 0.9 if a < 1 else 1
    yy = y / 8
    up = 0.92 - 0.8 * k
    on = yy > up and yy < 0.965
    r = 0
    if on and abs(f) < 0.62:
        g = sqrt(1 - (f / 0.62) ** 2)
        cap = min(1, (yy - up) * 8 / 0.31)
        g *= sqrt(max(1 - (1 - cap) ** 2, 0))
        hol = max(hol, 0.12 + 0.74 * g)
        r = 1
    ring = smoothstep(yy, 0.975, 0.98) * smoothstep(yy, 0.998, 0.993)
    return max(hol, ring * 0.9), smoothstep(a, 0.9, 1), r
f = flute(k=filled)
d = fine_detail(size=0.02, specks=0.25, pits=0.08, seed=1403)
rock_ = palette(colors=[(0, "#d9d5cc"), (0.5, "#e6e2d9"), (0.8, "#c9c4b9"), (0.95, "#d3c2a4")], size=0.2, seed=1404) * (0.75 + 0.5 * d.tone)
flow = vec2(fbm(freq=3, octaves=6, seed=1405) - 0.5, fbm(freq=3, octaves=6, seed=1406) - 0.5)
vein = warp(fbm(freq=3, octaves=8, gain=0.58, mode="ridged", seed=1407), by=flow, amount=0.25).smoothstep(0.6, 0.97)
w = weather(f.high, amount=0.35, seed=1408)
chip = colonies(density=f.arris, size=0.02, amount=0.12, edge=0.8, seed=1409).mask
stone = mix(rock_, "#a6a39d", 0.7 * vein)
stone = mix(stone, "#8c7c5f", 0.55 * w.grime * (1 - f.high)) 
material(relief=0.055, tile_size=0.9, base=surface(albedo=stone, roughness=0.42 + 0.2 * d.tone, height=0.1 + 0.75 * f.high - 0.12 * chip + 0.02 * d.height))
