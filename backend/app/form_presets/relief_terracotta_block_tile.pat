# Relief tile of stepped blocks, 80 cm across: small square prisms stand at many heights, unglazed terracotta with pale slip on the tops
pooling = 0.75      # how dark the glaze lies in the hollows
vary    = 0.3      # how much one tile differs from the next
@pixel(units=12, out="height id lift")
def lay(x, y):
    x, y = x + 0.37, y + 0.41
    i, j = floor(x) % 12, floor(y) % 12
    px, py = x - floor(x) - 0.5, y - floor(y) - 0.5
    e = 0.5 - max(abs(px), abs(py))
    lift = 0.1 + 0.9 * floor(5 * rnd(i, j, 51)) / 4
    return smoothstep(e, 0.0, 0.012), 1 + i + 12 * j, lift
t    = lay()
r    = tile_random(t.id, seed=28).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=742)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.5, seed=600)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.02, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (flow - 0.5)).clamp(), [(0.0, "#9a5a40"), (0.5, "#ad6b4c"), (1.0, "#bf8160")]) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, "#4f2c20", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#d9b79a", top * 0.35)
joint = mix("#8d8779", "#b3ac9d", d.tint)
material(relief=0.045, tile_size=0.8, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.75 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
