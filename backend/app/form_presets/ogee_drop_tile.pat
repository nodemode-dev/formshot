# Ogee tile, 90 cm across: curved onion-shaped tiles hang in staggered rows, chalky sage green with a hand-made edge
pooling = 0.5      # how dark the glaze lies in the hollows
vary    = 0.6      # how much one tile differs from the next
@pixel(units=6, out="height id lift")
def lay(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    e = 0.5 - max(abs(px), abs(py))
    u = x - 0.25 * cos(3.1415927 * y) * (1 - 0.22 * cos(6.2831853 * y))
    m = floor(x)
    lift = 1
    a = 0.5 + 0.5 * cos(3.1415927 * y) * (1.18 - 0.18 * cos(3.1415927 * y) ** 2)
    f = x / 2 - floor(x / 2)
    c, h2 = floor(x / 2) * 2 + 1, a
    if abs(x - c) > a:
        c = floor(x / 2 + 0.5) * 2
        h2 = 1 - a
        r2 = floor(y / 2) * 2 + 1
    else:
        r2 = floor(y / 2 + 0.5) * 2
    e = (h2 - abs(x - c)) * 0.62
    lift = 0.6 + 0.3 * smoothstep(e, 0, 0.35)
    return smoothstep(e, 0.03, 0.11), 1 + (c + 12) % 6 + 6 * ((r2 + 12) % 6), lift
t    = lay()
r    = tile_random(t.id, seed=808).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=34)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.25, seed=588)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.012, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (flow - 0.5)).clamp(), [(0.0, "#7f9178"), (0.5, "#93a38a"), (1.0, "#a8b59d")]) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, "#4a5646", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#d9cfb8", top * 0.35)
joint = mix("#b3ad9e", "#d0cbbd", d.tint)
material(relief=0.012, tile_size=0.9, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.42 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
