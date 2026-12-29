# Axe head tile, 70 cm across: double-bladed tiles with two round and two hollow sides, turned up and down, oxide red clay
pooling = 0.5      # how dark the glaze lies in the hollows
vary    = 0.7      # how much one tile differs from the next
@pixel(units=6, out="height id lift")
def lay(x, y):
    e, i, j = -9, 0, 0
    a, b = floor(x), floor(y)
    for m in range(5):
        u, v = a + (m == 1) - (m == 2), b + (m == 3) - (m == 4)
        p, q = x - u - 0.5, y - v - 0.5
        if (u + v + 12) % 2 == 1:
            p, q = q, p
        side = 0.5 + (0.5 - 4 * q * q * 0.5) * 0.36 - abs(p)
        cap = 0.5 - (0.5 - 4 * p * p * 0.5) * 0.36 - abs(q)
        d = min(side, cap)
        if d > e:
            e, i, j = d, u, v
    e = e
    lift = 0.7 + 0.2 * smoothstep(e, 0.0, 0.1)
    return smoothstep(e, 0.012, 0.052), 1 + (i + 6) % 6 + 6 * ((j + 6) % 6), lift
t    = lay()
r    = tile_random(t.id, seed=141).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=371)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.4, seed=857)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.012, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (flow - 0.5)).clamp(), [(0.0, "#8c4530"), (0.5, "#a35a3e"), (1.0, "#b9754f")]) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, "#4a2418", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#d9cfb8", top * 0.35)
joint = mix("#8d8779", "#b3ac9d", d.tint)
material(relief=0.008, tile_size=0.7, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.55 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
