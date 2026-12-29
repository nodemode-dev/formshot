# Hexagon armour, 1 m across: thick bevelled cells in graphite, inner ring line, edges worn to metal, some cells lit amber
lit  = 0.15        # share of lit cells
h    = hex(count=(5, 6), gap=0.008, bevel=0.02, height_var=0.2, wear=0.15, seed=1)
r, s = tile_random(h.id, seed=2).value, tile_random(h.id, seed=3).value
@pixel(units=1, out="d")
def rad(x, y):
    u, v = h.uv.x - 0.5, (h.uv.y - 0.5) * 1.1547
    return max(abs(u), abs(u) * 0.5 + abs(v) * 0.866)
q    = rad()
ringd = (0.02 - abs(q.d - 0.3)).smoothstep(0, 0.01)
core = (0.12 - q.d).smoothstep(0, 0.008)
d    = fine_detail(id=h.id, size=0.02, specks=0.3, pits=0.2, seed=4)
scr  = scratches(count=260, length=(0.01, 0.1), width=0.0012, angle_spread=180, breakup=0.3, seed=5)
wearm = ((h.edge.smoothstep(0.02, 0.3) * (1 - h.edge.smoothstep(0.5, 0.8))) * fbm(freq=16, octaves=6, gain=0.7, seed=6).smoothstep(0.42, 0.62)).threshold(0.5)
on   = (lit - s).smoothstep(0, 0.001)
paint = mix("#33373c", "#4a5057", 0.5 * r + 0.5 * d.tone)
col  = mix(mix(paint, "#1f2225", max(ringd, h.edge.smoothstep(0.8, 1))), mix("#a9adb0", "#c9ccce", d.tone), wearm)
glow = max(core, ringd) * on
material(relief=0.028, tile_size=1.0, base=surface(albedo=mix(col, "#ffcf87", glow), metallic=wearm, roughness=0.5 + 0.14 * d.tone - 0.18 * wearm + 0.08 * scr, height=0.85 * h.height - 0.1 * ringd + 0.06 * core - 0.03 * scr, emissive="#ff9a2e" * glow * 5))
