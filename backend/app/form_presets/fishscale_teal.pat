# Teal scallop tiles, 60 cm across: glazed fans that overlap row on row, the glaze pooled dark at each lower rim
pool = 0.6         # how dark the glaze gathers at the rim
@pixel(units=8, out="height id fan")
def scales(x, y):
    top, me, rad = -1, 0, 0
    for k in range(2):
        j = floor(y * 2) + k
        off = 0.5 * (abs(j) % 2)
        i = floor(x - off)
        dx, dy = x - (i + off + 0.5), y - j * 0.5
        r = hypot(dx, dy)
        if r < 0.5 and top < 0:
            top, me, rad = smoothstep(0.5 - r, 0.012, 0.06), 1 + (i + 8) % 8 + 8 * ((j + 16) % 16), r * 2
    return max(top, 0), me, rad
t    = scales()
r, s = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
flow = fbm(freq=16, octaves=6, gain=0.62, seed=4)
d    = fine_detail(id=t.id, size=0.02, specks=0.35, pits=0.2, seed=5)
face = t.height.smoothstep(0.02, 0.25)
deep = (t.fan * 0.75 + 0.3 * flow - 0.25 + 0.3 * (r - 0.5)).clamp()
glaze = ramp(deep, [(0, "#6fb3ab"), (0.45, "#2f8a88"), (0.75, "#176069"), (1, "#0c3f4d")]) * (1.1 - 0.3 * pool * t.fan.pow(4)) * (0.75 + 0.5 * d.tone)
joint = mix("#a7a196", "#c8c2b5", d.tint)
material(relief=0.014, tile_size=0.6, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.88, 0.08 + 0.12 * flow, face), height=0.55 * t.height + 0.3 * t.fan * face + 0.1 * s * face + 0.04 * flow))
