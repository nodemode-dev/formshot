# Fluted tile laid in quarter turns, 80 cm across: half-round ribs run up on one tile and across on the next, bottle green gloss, basket effect
pooling = 0.5      # how dark the glaze lies in the hollows
vary    = 0.3      # how much one tile differs from the next
@pixel(units=4, out="height id lift")
def lay(x, y):
    x, y = x + 0.37, y + 0.41
    i, j = floor(x) % 4, floor(y) % 4
    px, py = x - floor(x) - 0.5, y - floor(y) - 0.5
    e = 0.5 - max(abs(px), abs(py))
    u = px + 0.5
    if (i + j) % 2 == 1:
        u = py + 0.5
    w = u * 6 - floor(u * 6) - 0.5
    lift = (max(0, 1 - 4.2 * w * w)) ** 0.5
    return smoothstep(e, 0.006, 0.026), 1 + i + 4 * j, lift
t    = lay()
r    = tile_random(t.id, seed=372).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=766)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.25, seed=384)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.012, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (flow - 0.5)).clamp(), [(0.0, "#12392c"), (0.5, "#1d5441"), (1.0, "#2f7359")]) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, "#0f1f1a", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#8fb89c", top * 0.45)
joint = mix("#8d8779", "#b3ac9d", d.tint)
material(relief=0.022, tile_size=0.8, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.07 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
