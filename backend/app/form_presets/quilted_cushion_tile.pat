# Quilted cushion tile, 60 cm across: plump padded diamonds with a small button at each crossing, pearl grey gloss, boudoir wall
pooling = 0.5      # how dark the glaze lies in the hollows
vary    = 0.2      # how much one tile differs from the next
@pixel(units=6, out="height id lift")
def lay(x, y):
    a, b = x + y, x - y
    i, j = floor(a) % 12, floor(b) % 6
    px, py = a - floor(a) - 0.5, b - floor(b) - 0.5
    e = 0.5 - max(abs(px), abs(py))
    q = min(min(px + 0.5, 0.5 - px), min(py + 0.5, 0.5 - py))
    lift = (max(0, sin(3.1415927 * (px + 0.5)) * sin(3.1415927 * (py + 0.5)))) ** 0.42
    b = hypot(0.5 - abs(px), 0.5 - abs(py))
    if b < 0.1:
        lift = 0.35 + 0.4 * (max(0, 1 - b * b * 100)) ** 0.5
        e = 0.1 - b
    return smoothstep(e, 0.0, 0.02), 1 + i + 6 * j + 64 * (b < 0.1), lift
t    = lay()
r    = tile_random(t.id, seed=775).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=513)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.25, seed=747)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.012, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (flow - 0.5)).clamp(), [(0.0, "#b3b1ad"), (0.5, "#c4c2bd"), (1.0, "#d5d3cd")]) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, "#6d6a68", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#d9cfb8", top * 0.15)
joint = mix("#8d8779", "#b3ac9d", d.tint)
material(relief=0.04, tile_size=0.6, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.07 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
