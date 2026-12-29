# Metro station wall with a frieze, 1.6 m across: cream brick tiles with a cut edge, green bands and a row of blue and ochre lozenges, underground platform
vary = 0.18         # how much one tile differs from the next
pool = 0.35         # how cloudy the glaze is
shades = ["#d8d1b8", "#2f5f4c", "#2c4c84", "#c9953f", "#7a3a2c"]
rowset = [(0, 1.4, 2.4, 0), (1.4, 1.4, 2.4, 0), (2.8, 1.4, 2.4, 0), (4.2, 1.4, 2.4, 0), (5.6, 0.5, 2.4, 1), (6.1, 0.35, 1.2, 4), (6.45, 1.2, 1.2, 2), (7.65, 0.35, 1.2, 4), (8, 1.6, 2.4, 1)]
@pixel(units=9.6, out="height id edge kind_color uv")
def lay(x, y):
    e, k, me, qx, qy = 0, 0, 0, 0, 0
    for m, (top, tall1, wide, c) in enumerate(rowset):
        if y >= top and y < top + tall1:
            s = x / wide + 0.5 * (m % 2) * (c < 2)
            i = floor(s)
            qx, qy = (s - i - 0.5) * wide, y - top - tall1 / 2
            e = min(wide / 2 - abs(qx), tall1 / 2 - abs(qy))
            k = c
            me = 1 + (i + 16) % 8 + 16 * m
            if c == 2:
                w = 0.52 - abs(qx) - abs(qy)
                if w > 0:
                    e, k, me = w * 0.707, 3, me + 512
                else:
                    e = min(e, 0 - w * 0.707)
                    me = me + 1024 * (1 + (qx > 0) + 2 * (qy > 0))
    return smoothstep(e, 0.02, 0.2), me, e, shades[k], (qx * 0.3, qy * 0.3)
t    = lay()
r, q = tile_random(t.id, seed=518).value, tile_random(t.id, seed=220).value
flow = fbm(freq=14, octaves=6, gain=0.6, seed=194)
d    = fine_detail(id=t.id, size=0.02, specks=0.35, pits=0.22, seed=863)
face = t.height.smoothstep(0.02, 0.3)
rim  = t.height.smoothstep(1, 0.4) * face
glaze = t.kind_color * (1 + vary * (1.3 * r - 0.65) + 1.2 * pool * (flow - 0.5)) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, "#d9cfbd", 0.1 * rim)
grout = mix("#6f6a5e", "#908a7c", fbm(freq=110, octaves=4, gain=0.85, seed=269))
material(relief=0.009, tile_size=1.6, base=surface(albedo=mix(grout, glaze, face), roughness=mix(0.9, 0.06 + 0.12 * flow + 0.05 * q, face),
    height=0.8 * t.height + (0.16 * (t.uv.x * (q - 0.5) + t.uv.y * (r - 0.5)) + 0.08 * q + 0.04 * flow) * face + 0.02 * d.height))
