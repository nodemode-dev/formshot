# Machine plates, 1 m across: yellow painted steel with hex bolts and washers, chipped edges, grease runs
chips_ = 0.4       # paint chips
t    = tiles(count=(2, 2), gap=0.005, bevel=0.005, height_var=0.25, wear=0.2, align="edge", seed=1)
@pixel(units=2, out="bolt wash")
def bolts(x, y):
    best, ws = 0, 0
    px, py = x - floor(x + 0.5), y - floor(y + 0.5)
    ax, ay = 0.5 - abs(abs(px) - 0.0), 0.5 - abs(abs(py) - 0.0)
    ax, ay = abs(abs(x - floor(x) - 0.5) - 0.0), abs(abs(y - floor(y) - 0.5) - 0.0)
    for (cx, cy) in ((0.4, 0.4), (0.4, 0.0), (0.0, 0.4)):
        dx, dy = ax - cx, ay - cy
        r = hypot(dx, dy)
        an = 1.3 * (cx + 2 * cy)
        a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
        hx = max(abs(a), abs(a) * 0.5 + abs(b) * 0.866)
        if r < 0.062:
            ws = 1
            best = max(best, 0.3 * smoothstep(r, 0.062, 0.057))
        best = max(best, smoothstep(hx, 0.04, 0.036) * (0.9 + 0.1 * smoothstep(r, 0.036, 0.02)))
    return best, ws
b    = bolts()
d    = fine_detail(size=0.02, specks=0.3, pits=0.2, seed=2)
soft = fbm(freq=5, octaves=8, gain=0.68, seed=3)
k    = peel_off(height=max(t.height, b.bolt), amount=0.02 + 0.16 * chips_, size=0.02, rough=0.8, seed=4)
run  = trickle(b.wash, length=0.12, spacing=0.01, chance=0.35, width=0.005, seed=5)
paint = mix("#c98f12", "#ecb42e", 0.5 * d.tone + 0.5 * soft)
steel = k.gone.threshold(0.5)
col  = mix(mix(paint, "#3a2f22", max(run.out * 0.6, max(t.edge.smoothstep(0.5, 1), soft.smoothstep(0.62, 0.85) * 0.5))), mix("#7d7f81", "#a5a7a8", d.tone), steel)
material(relief=0.026, tile_size=1.0, base=surface(albedo=col, metallic=steel, roughness=0.42 + 0.16 * d.tone + 0.08 * steel, height=0.4 * t.height + 0.5 * b.bolt - 0.01 * steel + 0.02 * d.height))
