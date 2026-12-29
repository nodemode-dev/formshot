# Reflective tape on safety cloth, 30 cm across: silver bands of sealed honeycomb beads sewn on glowing lime polyester, workwear
grime = 0.35       # dirt on the tape
@pixel(units=6, out="tape st e")
def band(x, y):
    q = y % 3 - 1.5
    d = 0.62 - abs(q)
    s = smoothstep(abs(d - 0.07), 0.018, 0.008) * smoothstep(abs(x * 12 - floor(x * 12) - 0.5), 0.36, 0.26)
    return smoothstep(d, 0, 0.012), s, d
p    = band()
hx   = hex(count=(24, 28), gap=0.006, bevel=0.003, seed=24)
bead = worley(scale=230, jitter=0.4, seed=453)
net  = 1 - hx.height.smoothstep(0.2, 0.8)
@pixel(units=128, out="t")
def cl(x, y):
    i, j = floor(x), floor(y)
    if (i + j) % 2 == 0:
        return 1 - 3 * (x - i - 0.5) ** 2
    return 0.9 - 3 * (y - j - 0.5) ** 2
w    = cl()
fine = fbm(freq=128, octaves=4, gain=1.0, seed=288)
soft = fbm(freq=5, octaves=7, gain=0.64, seed=598)
lime = mix("#a9c91e", "#d3ec4a", 0.6 * w.t + 0.4 * fine)
sil  = mix(mix("#a9acb0", "#d5d7da", (1 - bead.f1).clamp()), "#8d9094", net * 0.8)
dirt = (soft.smoothstep(0.5, 0.75) * grime).clamp()
body = mix(mix(lime, sil, p.tape), "#6f6a56", dirt * 0.45)
body = mix(body, "#5a5d60", p.st * p.tape)
tp   = p.tape * (1 - p.st)
material(relief=0.0035, tile_size=0.3, base=surface(albedo=body, roughness=mix(0.72 + 0.1 * fine, 0.24 + 0.3 * dirt + 0.12 * net, tp), height=0.15 * w.t * (1 - p.tape) + 0.3 * p.tape + 0.16 * net * p.tape - 0.18 * p.st * p.tape + 0.4 * soft))
