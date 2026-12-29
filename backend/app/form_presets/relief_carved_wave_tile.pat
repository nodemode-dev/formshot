# Relief tile with carved waves, 1 m across: soft dunes run on from tile to tile, sand beige matt stoneware with a fine tooth
pooling = 0.4      # how dark the glaze lies in the hollows
vary    = 0.3      # how much one tile differs from the next
@pixel(units=3, out="height id lift")
def lay(x, y):
    x, y = x + 0.37, y + 0.41
    i, j = floor(x) % 3, floor(y) % 3
    px, py = x - floor(x) - 0.5, y - floor(y) - 0.5
    e = 0.5 - max(abs(px), abs(py))
    z = 4 * y + 0.55 * sin(2.0943951 * x) + 0.25 * sin(4.1887902 * x + 1.3)
    w = z - floor(z)
    lift = smoothstep(w, 0, 0.68) * smoothstep(w, 1, 0.68)
    return smoothstep(e, 0.004, 0.014), 1 + i + 3 * j, lift
t    = lay()
r    = tile_random(t.id, seed=436).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=814)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.45, seed=848)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.012, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (flow - 0.5)).clamp(), [(0.0, "#a8937a"), (0.5, "#b9a58b"), (1.0, "#c8b79e")]) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, "#6f5d4a", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#e0d3bd", top * 0.3)
joint = mix("#8d8779", "#b3ac9d", d.tint)
material(relief=0.03, tile_size=1, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.62 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
