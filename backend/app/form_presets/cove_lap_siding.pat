# Cove lap siding, 1.8 m across: level house boards with a hollow scooped along the top of each, thick old sage green paint alligatored and split off to grey wood
peeled = 0.35      # paint fallen off
grime = 0.3        # dirt under the laps
@pixel(units=8, out="h1 id uv f")
def lay(x, y):
    j = floor(y)
    f = y - j
    cove = 0.55 * smoothstep(f, 0.26, 0.02) ** 1.3
    s = floor(x / 4 + 0.37 * (j % 3) + 0.2) % 2
    q = x / 4 + 0.37 * (j % 3) + 0.2
    k = min(q - floor(q), 1 - q + floor(q)) * 4
    return (0.75 - cove + 0.12 * f) * smoothstep(k, 0.0, 0.015) * smoothstep(f, 1.0, 0.985), 1 + j + 8 * s, (x / 8, 0.5 + (f - 0.5) / 7), f
w    = lay()
g    = wood_grain(uv=w.uv, id=w.id, ring_scale=6, fiber_scale=46, splinters=0.4, knots=0.3, checks=0.4, seed=1711)
own  = tile_random(w.id, seed=1712).value
soft = fbm(freq=4, octaves=9, gain=0.67, seed=1713)
k    = peel_off(w.h1, id=w.id, amount=0.8 * peeled, size=0.04, stretch=3, rough=0.5, curl=0.7, seed=1714)
alli = fractures(mode="network", scale=26, width=0.0014, branches=0.5, seed=1715).depth * soft.smoothstep(0.4, 0.6) * (1 - k.gone)
d    = fine_detail(size=0.03, specks=0.3, pits=0.15, seed=1716)
wall = mix("#8d9b7d", "#aab69a", 0.4 * own + 0.6 * soft) * (0.72 + 0.56 * d.tone)
wall = mix(wall, "#54604a", 0.6 * alli)
wall = mix(wall, ramp(g.grain, ["#6d655b", "#948b7e", "#b5ac9e"]) * (1 - 0.6 * g.checks), k.gone)
wall = mix(wall, "#5d5a4b", (grime * (1.2 * w.f.smoothstep(0.18, 0.0) + soft.smoothstep(0.5, 0.8))).clamp(0, 0.75))
material(relief=0.022, tile_size=1.8, base=surface(albedo=wall, roughness=mix(0.5, 0.88, k.gone), height=w.h1 + 0.05 * k.height + 0.05 * g.height * k.gone - 0.04 * alli))
