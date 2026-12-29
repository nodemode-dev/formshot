# Tilted hexagon tile, 90 cm across: black satin hexagons lean in six directions so the wall glitters like cut coal
pooling = 0.5      # how dark the glaze lies in the hollows
vary    = 0.3      # how much one tile differs from the next
@pixel(units=7, out="height id lift")
def lay(x, y):
    y2 = y * 8 / 7
    e, i, j, px, py = -9, 0, 0, 0, 0
    for m in range(9):
        b = floor(y2) + m % 3 - 1
        a = floor(x - 0.5 * (b % 2)) + floor(m / 3) - 1
        u, v = x - 0.5 * (b % 2) - a - 0.5, (y2 - b - 0.5) * 0.8660254
        q = 0.5 - max(abs(u), abs(u) * 0.5 + abs(v) * 0.8660254)
        if q > e:
            e, i, j, px, py = q, (a + 7) % 7, (b + 8) % 8, u, v
    e = e
    a = 1.0471976 * floor(6 * rnd(i, j, 41)) + 0.5236
    lift = 0.5 + 0.8 * (px * cos(a) + py * sin(a))
    return smoothstep(e, 0.008, 0.043), 1 + i + 7 * j, lift
t    = lay()
r    = tile_random(t.id, seed=682).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=320)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.25, seed=238)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.012, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (flow - 0.5)).clamp(), [(0.0, "#26282b"), (0.5, "#303236"), (1.0, "#3e4146")]) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, "#1e1f21", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#6d7278", top * 0.5)
joint = mix("#8d8779", "#b3ac9d", d.tint)
material(relief=0.035, tile_size=0.9, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.3 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
