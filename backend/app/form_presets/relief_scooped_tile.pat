# Scooped glaze tile, 70 cm across: every tile holds one round hollow, off the middle, where aqua glaze stands deep and clear
pooling = 0.3      # how dark the glaze lies in the hollows
vary    = 0.3      # how much one tile differs from the next
@pixel(units=5, out="height id lift")
def lay(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    e = 0.5 - max(abs(px), abs(py))
    ox, oy = 0.16 * (rnd(i, j, 21) - 0.5), 0.16 * (rnd(i, j, 22) - 0.5)
    s = 0.36 + 0.07 * rnd(i, j, 23)
    q = min(1, hypot(px - ox, py - oy) / s)
    lift = 0.15 + 0.85 * smoothstep(q, 0.0, 1.0)
    return smoothstep(e, 0.008, 0.058), 1 + i + 5 * j, lift
t    = lay()
r    = tile_random(t.id, seed=91).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=37)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.25, seed=151)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.012, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (flow - 0.5)).clamp(), [(0.0, "#4f9c9a"), (0.5, "#6db3ab"), (1.0, "#93c9bd")]) * (0.8 + 0.4 * d.tone)
glaze = mix("#1d5f6c", glaze, t.lift.smoothstep(0.1, 0.95))
glaze = mix(glaze, "#123f4a", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#d9cfb8", top * 0.4)
joint = mix("#8d8779", "#b3ac9d", d.tint)
material(relief=0.035, tile_size=0.7, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.05 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
