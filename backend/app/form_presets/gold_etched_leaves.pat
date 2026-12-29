# Gold, 30 cm across: etched with sprigs of paired leaves in rows
etch = 0.5      # depth of the etching
dirt = 0.3         # grime in the hollows and finger marks
@pixel(units=5, out="height id")
def sprig(x, y):
    j = floor(y)
    u = x + 0.5 * (j % 2)
    i = floor(u)
    px, py = abs(u - i - 0.5), y - j
    best, me = max(0.012 - px, 0) * (py < 0.9) * 40, 1 + i % 5 + 5 * j
    for k in range(5):
        cy, s = 0.16 + 0.17 * k, 0.2 - 0.025 * k
        a, b = (px - 0.02) * 0.8 + (py - cy) * 0.6, (py - cy) * 0.8 - (px - 0.02) * 0.6
        t = a / (s * 1.5)
        if t > 0 and t < 1 and abs(b) < 0.075 * sin(3.1416 * t):
            best, me = 0.9 - 0.5 * (abs(b) < 0.008), 100 + k + 5 * (i % 5 + 5 * j)
    return best, me
v    = sprig()
r    = tile_random(v.id, seed=112).value
m    = v.height.smoothstep(0.1, 0.3)
a    = fbm(freq=120, octaves=3, gain=0.9, seed=113)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#dcae58", "#f3d694", (0.5 * m * r + 0.3 * a + 0.3 * (1 - m)).clamp())
col  = mix(col, "#c09a5a", mark * 0.5)
material(relief=0.0014, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=(0.12 + 0.32 * m + 0.08 * a + 0.1 * r * m + 0.15 * mark).clamp(), height=0.6 - etch * m * (0.5 + 0.2 * r) + 0.04 * a))
