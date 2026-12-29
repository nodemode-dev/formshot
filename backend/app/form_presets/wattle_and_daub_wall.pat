# Wattle and daub, 1.1 m across: woven hazel rods round upright stakes, clay daub with straw fallen away in places so that the basket shows
fallen = 0.6       # how much of the daub has come off
straw = 0.5        # chopped straw in the clay
@pixel(units=12, out="height id uv_x")
def rods(x, y):
    j = floor(y / 0.5 + 0.12 * fbm(x, y, 3, 2, 3))
    v = y / 0.5 + 0.12 * fbm(x, y, 3, 2, 3) - j
    s = 1 - 2 * (j % 2)
    over = 0.5 + 0.5 * s * cos(3.14159265 * x / 2)
    r = 0.46 + 0.05 * rnd(j % 24, 1, 5)
    rod = sqrt(max(1 - ((v - 0.5) / r) ** 2, 0)) * 0.35 + 0.65 * over
    px = x - 2 * round(x / 2)
    k = round(x / 2) % 6
    post = 0.62 * (abs(px) < 0.32) + 0.3 * sqrt(max(1 - (px / 0.32) ** 2, 0))
    if post > rod:
        return post, 100 + k, x
    return rod * (abs(v - 0.5) < r), 1 + j % 24, v
w    = rods()
own  = tile_random(w.id, seed=791).value
d    = fine_detail(id=w.id, size=0.03, specks=0.3, pits=0.3, seed=792)
bark = ramp(own, ["#8a7250", "#a78c64", "#746046", "#b89d74"]) * (0.45 + d.tone) * (0.4 + 0.8 * w.height)
e    = fine_detail(size=0.025, specks=0.5, pits=0.5, cracks=0.3, seed=793)
hay  = scatter(count=1400, shape="line", size=0.024, aspect=0.035, scale=(0.4, 1), seed=794).height * (0.3 + straw)
crk  = fractures(mode="network", scale=6, width=0.004, wiggle=0.7, branches=0.7, seed=795).depth
clay = mix(mix("#a5845c", "#c0a077", e.tint) * (0.5 + e.tone), "#d3bb84", hay.smoothstep(0.1, 0.5) * 0.7) * (1 - 0.6 * crk)
f    = fbm(freq=3, octaves=9, gain=0.6, seed=796)
gone = (f - 0.73 + 0.42 * fallen).smoothstep(0, 0.012)
lump = fbm(freq=9, octaves=5, gain=0.5, seed=797)
wall = mix(clay, bark, gone)
material(relief=0.045, tile_size=1.1, base=surface(albedo=wall, roughness=0.95, height=mix(1.15 + 0.25 * lump + 0.1 * e.height - 0.2 * crk + 0.05 * hay, 0.9 * w.height + 0.05 * d.height, gone)))
