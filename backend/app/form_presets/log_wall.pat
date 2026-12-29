# Log cabin wall, 2 m across: round peeled logs, hewn flats and long checks, oakum chinking between them
age  = 0.55        # silvering of the logs
@pixel(units=7, out="height id uv chink")
def logs(x, y):
    yy = y + 0.07 * noise(x, y, 3, 1.5, 3)
    j = floor(yy)
    b = yy - j - 0.5
    dome = sqrt(max(1 - (b / 0.53) ** 2, 0))
    e = 0.5 - abs(b)
    ch = smoothstep(e + 0.02 * fbm(x, y, 0.3, 0.3, 5), 0.11, 0.08)
    return dome, 1 + (j + 7) % 7, (x / 7, b + 0.5), ch
l    = logs()
w    = wood_grain(uv=l.uv, id=l.id, ring_scale=10, ring_warp=0.5, fiber_scale=180, fiber_strength=0.7, knots=0.4, knot_size=0.02, checks=0.5, direction="x", seed=2)
r    = tile_random(l.id, seed=3).value
sun  = fbm(freq=5, octaves=7, gain=0.65, seed=4)
warm = ramp(w.grain, [(0, "#6d4426"), (0.5, "#9b6a3d"), (1, "#bd8c57")])
grey = ramp(w.grain, [(0, "#5a5048"), (0.5, "#8a7f73"), (1, "#aba092")])
wood = mix(warm, grey, (age + 0.8 * (sun - 0.5)).clamp()) * (0.82 + 0.3 * r)
wood = mix(mix(wood, "#3b2516", w.knots * 0.7), "#1e1611", w.checks * 0.85)
moss = fbm(freq=48, octaves=6, gain=0.85, seed=5)
fill = mix("#5e543f", "#99896a", moss)
material(relief=0.075, tile_size=2.0, base=surface(albedo=mix(wood, fill, l.chink), roughness=0.84 + 0.08 * l.chink, height=mix(0.88 * l.height + 0.06 * w.height, 0.62 + 0.12 * moss, l.chink)))
