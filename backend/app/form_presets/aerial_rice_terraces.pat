# Rice terraces, 250 m across: narrow flooded steps winding along the hillsides, sky-bright water, green shoots and grassy banks
flooded = 0.55     # share of fields under water
@pixel(units=1, out="n f")
def hill(x, y):
    s = 0.5 + 0.5 * noise(x, y, 0.5, 0.5, 161) + 0.16 * noise(x, y, 0.2, 0.2, 162) + 0.03 * noise(x, y, 0.07, 0.07, 163) + 0.006 * noise(x, y, 0.02, 0.02, 164)
    z = s * 17
    return floor(z), z - floor(z)
t    = hill()
@pixel(units=1, out="id part")
def plots(x, y):
    n = t.n
    k = 4 + floor(3 * rnd(n + 40, 1, 165))
    p = (x if rnd(n + 40, 2, 165) > 0.5 else y) * k + rnd(n + 40, 3, 165) + 0.08 * noise(x, y, 0.1, 0.1, 166)
    g = p - floor(p)
    return 1 + (n + 40) * 8 + floor(p) % k, smoothstep(min(g, 1 - g), 0.035, 0.015)
p    = plots()
r, k = tile_random(p.id, seed=167).value, tile_random(p.id, seed=168).value
wall = t.f.smoothstep(0.76, 0.96)
bund = max(t.f.smoothstep(0.14, 0.05), p.part * (1 - wall))
inn  = (1 - wall) * (1 - bund)
d    = fine_detail(size=0.012, specks=0.5, pits=0.4, seed=169)
wat  = (flooded - r).smoothstep(0, 0.02) * inn
soft = fbm(freq=4, octaves=6, gain=0.6, seed=170)
sh   = scatter(count=9000, size=0.003, scale=(0.4, 1), seed=171).height * (k - 0.5).smoothstep(0, 0.1)
rice = ramp(k, ["#7fa03c", "#9db84c", "#5f8636", "#b9b655"]) * (0.6 + 0.8 * d.tone)
ban  = mix("#4c6a2c", "#7a8c46", d.tint) * (0.5 + 0.9 * d.tone)
mir  = mix(ramp(soft, [(0.3, "#5e7480"), (0.7, "#a3b5ba")]), "#5d5038", 0.35 * k)
mir  = mix(mir, "#7b9c45", sh.smoothstep(0.2, 0.5) * 0.7)
col  = mix(mix(ban, mix(ban, "#7a5f40", 0.45), wall), mix(rice, mir, wat), inn)
h    = (t.n + 0.9 * wall + 0.16 * bund) / 17
material(relief=0.1, tile_size=250, base=surface(albedo=col, roughness=mix(0.92, 0.06, wat), height=h + 0.006 * d.height * (1 - wat)))
