# Relief tile with rings of rain, 1 m across: ripples spread from drops that fell on the joints and cross each other, pale blue glass glaze
pooling = 0.7      # how dark the glaze lies in the hollows
vary    = 0.3      # how much one tile differs from the next
@pixel(units=3, out="height id lift")
def lay(x, y):
    x, y = x + 0.37, y + 0.41
    i, j = floor(x) % 3, floor(y) % 3
    px, py = x - floor(x) - 0.5, y - floor(y) - 0.5
    e = 0.5 - max(abs(px), abs(py))
    lift = 0
    for ox, oy, f in ((0, 0, 15), (2, 1, 19), (1, 2, 17)):
        u, v = x - ox - 3 * floor((x - ox) / 3 + 0.5), y - oy - 3 * floor((y - oy) / 3 + 0.5)
        q = hypot(u, v)
        lift = lift + cos(q * f) * smoothstep(q, 1.45, 0.1)
    lift = 0.45 + 0.3 * lift
    return smoothstep(e, 0.004, 0.016), 1 + i + 3 * j, lift
t    = lay()
r    = tile_random(t.id, seed=325).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=363)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.25, seed=737)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.012, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (flow - 0.5)).clamp(), [(0.0, "#8fb0bd"), (0.5, "#a5c2cb"), (1.0, "#bfd5d9")]) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, "#3f6a80", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#d9cfb8", top * 0.3)
joint = mix("#8d8779", "#b3ac9d", d.tint)
material(relief=0.02, tile_size=1, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.05 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
