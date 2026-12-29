# Ruin marble, 40 cm across: Florentine landscape stone: skylines of ruined brown towers under a pale banded sky, shifted along fine cracks

towers = 0.6       # how tall the ruins stand
@pixel(units=24, out="kind e v who")
def ruins(x, y, k):
    y = y + 3
    q = floor(y / 12)
    r = (q + 4) % 2
    v = y - 12 * q + 0.12 * fbm(x, y, 0.8, 0.8, 561, 4)
    x = x + 0.1 * fbm(x, y, 0.8, 0.8, 562, 4)
    kind, e, who = 0, 0, 0
    for z in range(2):
        c = 16 if z == 0 else 24
        n = floor(x * c / 24)
        u = (n + 4 * c) % c
        up = (0.8 + 8.5 * k * rnd(u, r + 5 * z, 563) ** 1.3) * (0.55 + 0.45 * noise(x, r * 5.0 + z, 8, 1, 564))
        m = (floor(x * c / 8) + 24 * c) % (3 * c)
        up += 0.55 * rnd(m, r + 7 * z, 565)
        d = v - (10 - 1.6 * (1 - z)) + up
        if d > 0:
            kind, e, who = z + 1, d, 1 + u + 30 * z + 60 * r
    return kind, e, v, who
r = ruins(k=towers)
d = fine_detail(size=0.02, specks=0.3, pits=0.06, seed=566)
own = tile_random(r.who, seed=567).value
blot = fbm(freq=7, octaves=8, gain=0.64, seed=568)
strata = warp(aniso_noise(scale=(2, 34), octaves=3, gain=0.6, seed=569), amount=0.03, freq=3, seed=571)
low = (r.v / 12).clamp()
sky = ramp(0.55 * strata + 0.6 * low, [(0.15, "#c3b796"), (0.4, "#e2dac4"), (0.7, "#d3cdbd"), (0.95, "#b7b5ab")])
wall = ramp(0.4 * own + 0.55 * blot + 0.1 * r.e, [(0.1, "#33261f"), (0.35, "#5f4433"), (0.6, "#8a694d"), (0.95, "#b0936f")])
wall = mix(mix(wall, "#c2a984", 0.45 * (r.kind == 1)), "#cbb893", (low - 0.8).smoothstep(0, 0.2) * 0.85)
wall = mix(wall, "#2f221b", 0.6 * (0.3 - r.e).smoothstep(0, 0.25))
hair = fractures(mode="network", scale=6, width=0.0018, wiggle=0.15, branches=0.6, rough=0.1, seed=570).depth
stone = mix(mix(sky, wall, r.kind > 0), "#eee6d6", 0.6 * hair) * (0.68 + 0.64 * d.tone)
material(relief=0.0006, tile_size=0.4, base=surface(albedo=stone, roughness=0.14 + 0.12 * d.tone, height=0.5 + 0.1 * d.height))
