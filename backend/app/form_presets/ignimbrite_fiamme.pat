# Ignimbrite, 50 cm across: welded ash with flattened black glass flames all lying one way in brick-pink rock, small white crystals

flames = 0.65      # how many glass flames
@pixel(units=7, out="inside id")
def fire(x, y):
    best, who = -9, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 14) % 7, (j + 14) % 7
            if rnd(u, v, 400) < 0.9:
                me = 1 + u + 7 * v
                px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 397) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 398) - 0.5)
                l, w = 0.25 + 0.65 * rnd(u, v, 391) ** 1.5, 0.03 + 0.08 * rnd(u, v, 392)
                py += 0.12 * px * (rnd(u, v, 393) - 0.5) + 0.05 * sin(px * 5 + 6 * rnd(u, v, 394))
                fr = noise(px * 5 + me * 3.3, py * 12, 1, 1, 395) + 0.6 * noise(x, y, 0.12, 0.05, 396)
                e = 1 - pow(abs(px) / l, 1.3) * (1 + 0.5 * fr) - abs(py) / w * (1 + 0.45 * fr)
                if e > best:
                    best, who = e, me
    return best, who
f = fire()
some = f.inside.smoothstep(0, 0.12) * (flames + 0.1 - tile_random(f.id, seed=401).value).smoothstep(0, 0.02)
own = tile_random(f.id, seed=402).value
flow = warp(aniso_noise(scale=(7, 70), octaves=4, gain=0.65, seed=403), amount=0.025, freq=4, octaves=3, seed=404)
bits = scatter(count=900, size=0.006, scale=(0.3, 1), shape="chip", profile="flat", value=(0.4, 1), seed=405)
d = fine_detail(size=0.02, specks=0.6, pits=0.3, seed=406)
bed = ramp(flow, [(0.2, "#8f5a4a"), (0.45, "#a87462"), (0.65, "#c09280"), (0.85, "#7f5145")])
glass = mix("#262426", "#4a4245", own * 0.7 + 0.5 * flow)
stone = mix(mix(bed, "#e2d8cc", (bits > 0.2) * 0.9), glass, some) * (0.58 + 0.84 * d.tone)
material(relief=0.008, tile_size=0.5, base=surface(albedo=stone, roughness=mix(0.82, 0.24, some) + 0.12 * d.tone, height=0.5 + 0.14 * d.height + 0.08 * flow - 0.12 * some))
