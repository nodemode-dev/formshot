# Gingerbread wall, 40 cm across: baked brown biscuit bricks glued with thick white icing that oozes, sugar dots and candy buttons on some
ooze = 0.5         # how far the icing swells out
t    = tiles(count=(3, 6), row_offset=0.5, gap=0.02, bevel=0.012, corner=0.014, height_var=0.25, wear=0.35, seed=821)
r, q = tile_random(t.id, seed=822).value, tile_random(t.id, seed=823).value
@pixel(units=1, out="pipe but bh")
def trim(x, y):
    u, v = t.uv.x - 0.5, (t.uv.y - 0.5) * 0.5
    k = q(x, y)
    m = max(abs(u) - 0.5 + 0.11, abs(v) - 0.25 + 0.085)
    a = (u + v) * 26
    d = 0
    if k > 0.6:
        s = (u + 0.5) * 9
        d = smoothstep(abs(v - 0.035 * sin(u * 40)), 0.018, 0.01) * (abs(u) < 0.36)
    elif k > 0.3:
        s = u * 8
        d = smoothstep(hypot(s - floor(s) - 0.5, (abs(v) - 0.12) * 8), 0.24, 0.18) * (abs(u) < 0.37)
    b = 0
    if k < 0.3:
        s = u * 3.4 + 0.5
        b = sqrt(max(1 - (hypot((s - floor(s) - 0.5) / 3.4, v) / 0.085) ** 2, 0)) * (abs(s - 0.5) < 1.5)
    return d, floor(u * 3.4 + 0.5) + 2, b
c    = trim()
crumb = fine_detail(size=0.02, specks=0.4, pits=0.6, cracks=0.2, seed=824)
soft = fbm(freq=6, octaves=5, seed=825)
bis  = mix("#8a4f28", "#b87538", (0.5 * soft + 0.5 * r)) * (0.65 + 0.7 * crumb.tone)
bis  = mix(bis, "#6a381c", t.edge.smoothstep(0.1, 0.5) * 0.5)
wob  = fbm(freq=14, octaves=3, seed=826)
ice  = (t.edge + 0.5 * (wob - 0.5) - 0.75 + 0.35 * ooze).smoothstep(0, 0.12)
bump = (0.6 + 0.4 * wob) * ice.pow(0.5)
bc   = ramp((c.but / 4), [(0, "#d63a3a"), (0.4, "#f0b83a"), (0.6, "#4fa85a")], interpolation="constant")
bm   = c.bh.smoothstep(0.05, 0.2)
wh   = max(ice, c.pipe)
material(relief=0.04, tile_size=0.4, base=surface(albedo=mix(mix(bis, mix("#e6dfd6", "#f0ece6", wob), wh), bc, bm), roughness=mix(mix(0.85, 0.45, wh), 0.12, bm), height=0.5 * t.height + 0.08 * crumb.height + 0.42 * bump + 0.1 * c.pipe + 0.22 * c.bh))
