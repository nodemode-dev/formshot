# Pool edge grip tile, 80 cm across: long white tiles with rounded finger lip and fine ribs, every fourth course cobalt, public baths
pooling = 0.45      # how dark the glaze lies in the hollows
vary    = 0.2      # how much one tile differs from the next
@pixel(units=8, out="height id lift blue")
def lay(x, y):
    j = floor(y)
    i = floor(x / 2 + 0.5 * (j % 2))
    px, py = 2 * (x / 2 + 0.5 * (j % 2) - i - 0.5), y - j - 0.5
    e = min(1 - abs(px), 0.5 - abs(py))
    c = j % 4
    w = (py + 0.5)
    lift = 0.35
    if c == 1:
        lift = 0.35 + 0.65 * sin(3.1415927 * w) ** 0.6
    elif c == 2:
        lift = 0.25 + 0.25 * abs(sin(w * 25.13))
    elif c == 3:
        lift = 0.35 - 0.3 * smoothstep(abs(w - 0.5), 0.35, 0.2)
    blue = 1 * (c == 3)
    return smoothstep(e, 0.02, 0.07), 1 + (i + 8) % 4 + 8 * j, lift, blue
t    = lay()
r    = tile_random(t.id, seed=888).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=290)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.25, seed=764)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.012, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (flow - 0.5)).clamp(), [(0.0, "#cfd2cd"), (0.5, "#d9dbd5"), (1.0, "#e2e3dd")]) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, "#234a8a" * (0.8 + 0.4 * d.tone), t.blue)
glaze = mix(glaze, "#6d7a80", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#d9cfb8", top * 0.1)
joint = mix("#8d8779", "#b3ac9d", d.tint)
material(relief=0.018, tile_size=0.8, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.09 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
