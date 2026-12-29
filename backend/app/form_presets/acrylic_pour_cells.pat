# Acrylic pour cells, 40 cm across: fluid paint that opened into round cells of every size, turquoise, navy, white and magenta with dark lacing
spread = 0.5       # how many cells have opened
flow = vec2(fbm(freq=2, octaves=3, gain=0.5, seed=850) - 0.5, fbm(freq=2, octaves=3, gain=0.5, seed=857) - 0.5)
base_ = warp(fbm(freq=3, octaves=5, gain=0.55, seed=864), by=flow, amount=0.35).auto_levels()
bend = vec2(fbm(freq=6, octaves=3, gain=0.5, seed=871) - 0.5, fbm(freq=6, octaves=3, gain=0.5, seed=878) - 0.5)
a    = scatter(count=int(20 + 50 * spread), size=0.1, scale=(0.4, 1), value=(0.3, 1), profile="flat", softness=0, evenness=0.6, seed=885)
b    = scatter(count=int(100 + 260 * spread), size=0.045, scale=(0.3, 1), value=(0.3, 1), profile="flat", softness=0, evenness=0.3, seed=892)
c    = scatter(count=int(500 + 1400 * spread), size=0.016, scale=(0.2, 1), value=(0.3, 1), profile="flat", softness=0, seed=899)
ground = ramp(base_, [(0, "#16305c"), (0.3, "#1f5a8a"), (0.48, "#f0eee6"), (0.56, "#2a9aa6"), (0.75, "#8fd3cc"), (0.88, "#c23a7a"), (1, "#f0eee6")])
def cell(under, p, v):
    r = (p.uv.x * p.uv.x + p.uv.y * p.uv.y).pow(0.5)
    ins = ramp((v * 3.7 + 0.45 * r.pow(2)).fract(), [(0, "#2aa3ab"), (0.3, "#ece9df"), (0.45, "#1b3a6b"), (0.65, "#7fd0ca"), (0.85, "#d35a92"), (1, "#2aa3ab")])
    ring_ = mix(ins, mix("#1c2440", "#e9e4d6", (v * 5).fract().threshold(0.6)), r.smoothstep(0.76, 0.86))
    return mix(under, ring_, p.height.threshold(0.1))
col  = cell(cell(cell(ground, c, tile_random(c.id, seed=906).value), b, tile_random(b.id, seed=913).value), a, tile_random(a.id, seed=920).value)
top  = max(a.height, b.height).threshold(0.1).blur(0.004)
wave = fbm(freq=5, octaves=3, gain=0.4, seed=927)
material(relief=0.0015, tile_size=0.4, base=surface(albedo=warp(col, by=bend, amount=0.05), metallic=0, roughness=0.1 + 0.06 * wave, height=0.5 + 0.3 * wave - 0.04 * warp(top, by=bend, amount=0.05)))
