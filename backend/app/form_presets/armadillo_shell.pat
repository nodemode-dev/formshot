# Armadillo shell, 15 cm across: jointed bands of long narrow plates, each row sliding under the next, bristles between
worn = 0.4         # polish on the high plates
@pixel(units=1, out="height id edge pit")
def bands(x, y):
    yy = y * 8
    j = floor(yy)
    b = yy - j
    u = x * 26 + 0.5 * (j % 2) + 0.12 * noise(x, y, 0.1, 0.1, 651)
    i = floor(u)
    a = u - i - 0.5
    taper = 0.47 - 0.16 * smoothstep(b, 0.25, 1.0)
    e = min((taper - abs(a)) / 2.4, min(b - 0.02, 0.93 - b) * 0.8)
    v = 0
    if b > 0.3:
        w = u + 0.5
        q = w - floor(w) - 0.5
        v = min((0.16 * smoothstep(b, 0.25, 0.9) + 0.02 - abs(q)) / 2.4, 0.9 - b)
    edge = max(e, v)
    me = 1 + i % 26 + 26 * (j % 8) + 200 * (v > e)
    pit = smoothstep(abs(abs(a) - 0.25), 0.05, 0.0)
    return 0.25 + 0.4 * b + 0.3 * smoothstep(edge, 0.0, 0.06) - 0.5 * smoothstep(b, 0.93, 0.99), me, edge, pit
p    = bands()
r    = tile_random(p.id, seed=655).value
d    = fine_detail(id=p.id, size=0.03, specks=0.4, pits=0.4, seed=656)
horn = mix("#6e5a48", "#a8917a", 0.6 * r + 0.4 * d.tone) * (0.55 + 0.9 * d.tone)
on   = p.edge.smoothstep(0.0, 0.03)
col  = mix("#b98f7a", horn, on)
hair = scratches(count=420, length=(0.03, 0.06), width=0.0016, angle=92, angle_spread=36, curve=0.3, seed=657)
col  = mix(mix(col, "#cbb79c", (p.height - 0.7).smoothstep(0, 0.2) * worn), "#e3d6bf", hair * 0.55)
material(relief=0.05, tile_size=0.15, base=surface(albedo=col, roughness=0.55 - 0.2 * worn * on + 0.15 * d.tint, height=p.height + 0.05 * d.height + 0.05 * hair))
