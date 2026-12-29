# Leaf pores under the microscope, 1 mm across: jigsaw skin cells of a leaf with stomata between them, pairs of lip-shaped guard cells full of green grains
opening = 0.5      # how far the pores are open
depth = 0.5        # how deep it is, from flat to strong
@pixel(units=7, out="d who lip pore grain")
def skin(x, y):
    px = x + 0.3 * sin(6.2832 * y * 10 / 7 + 2 * noise(x, y, 2, 2, 6081)) * 0.5 + 0.18 * noise(x, y, 0.5, 0.5, 6082)
    py = y + 0.3 * sin(6.2832 * x * 10 / 7 + 2 * noise(x, y, 2, 2, 6083)) * 0.5 + 0.18 * noise(x, y, 0.5, 0.5, 6084)
    d, who = cells(px, py, 1.4, 6085)
    lip, po, gr = 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x / 1.75) + m - 1, floor(y / 1.75) + n - 1
            a, b = (i + 4) % 4, (j + 4) % 4
            if rnd(a, b, 6087) < 0.72:
                t = 6.2832 * rnd(a, b, 6088)
                dx, dy = x - 1.75 * (i + 0.3 + 0.4 * rnd(a, b, 6089)), y - 1.75 * (j + 0.3 + 0.4 * rnd(a, b, 6090))
                u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
                r = hypot(u / 0.5, v / 0.36)
                if r < 1.12:
                    hole = 0.05 + 0.1 * opening
                    q = hypot(u / 0.27, v / hole)
                    po = smoothstep(q, 1.0, 0.75)
                    mid = 1 - abs((r - 0.62) / 0.42)
                    lip = max(smoothstep(r, 1.12, 0.98), 0.01) * clamp(0.35 + 0.8 * mid, 0.1, 1)
                    if abs(v) < 0.02 and q > 1:
                        lip = lip * 0.5
                    gr = smoothstep(noise(x, y, 0.09, 0.09, 6092), 0.1, 0.4) * smoothstep(r, 1.0, 0.85) * (1 - po)
    return d, who, lip, po, gr
f    = skin()
gran = fbm(freq=60, octaves=4, gain=0.7, seed=6095)
soft = fbm(freq=4, octaves=5, seed=6096)
on   = f.lip.smoothstep(0.0, 0.08)
wall = f.d.smoothstep(0.08, 0.02) * (1 - on)
cell = mix("#a9cfa4", "#d3e3bd", 0.6 * f.who + 0.4 * gran)
guard = mix(mix("#7fb56a", "#a3cf80", f.lip), "#2f7a35", f.grain * 0.85)
col  = mix(mix(mix(cell, "#e9f0d8", f.d.smoothstep(0.15, 0.05) * 0.5), "#5a8f5c", wall * 0.75), guard, on)
col  = mix(col, "#23392a", f.pore)
material(relief=0.045 * (0.5 + depth), tile_size=0.001, base=surface(albedo=col * (0.85 + 0.25 * gran), roughness=0.2 + 0.28 * gran + 0.1 * wall, height=0.3 + 0.3 * f.d.smoothstep(0, 0.35) * (1 - on) + on * (0.25 + 0.55 * f.lip) - 0.55 * f.pore + 0.05 * f.grain + 0.06 * soft))
