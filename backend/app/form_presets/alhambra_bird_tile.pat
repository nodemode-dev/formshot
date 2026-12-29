# Alhambra little bird tile, 70 cm across: curved three-winged pieces that whirl round each other, teal, ochre, black and white, nasrid pajarita pattern
vary  = 0.3       # how much one piece differs from the next
chips = 0.3       # bare clay along the edges
shades = ["#ddd5c3", "#1f7478", "#c08c2f", "#2b2a2e"]
@pixel(units=5, out="height id edge kind_color uv")
def lay(x, y):
    q = y * 5.196152 / 5
    p = x
    e, tot = 9, 0
    w0, w1, w2 = 0, 0, 0
    for m in range(3):
        a = 2.0943951 * m
        nx, ny = -sin(a), cos(a)
        w = (p * nx + q * ny) / 0.8660254
        s = p * cos(a) + q * sin(a) + 0.5 * floor(w + 0.5)
        f = w - 0.36 * sin(6.2831853 * s)
        e = min(e, abs(f - floor(f + 0.5)) * 0.6)
        if m == 0:
            w0 = floor(f)
        elif m == 1:
            w1 = floor(f)
        else:
            w2 = floor(f)
    g = -(w0 + w1 + w2) / 3
    cy = 0.8660254 * (w0 + g)
    cx = -(0.8660254 * (w1 + g) + 0.5 * cy) / 0.8660254
    mx, my = (round(cx * 4) + 200) % 20, (round(cy * 3.4641) + 180) % 18
    k = (g > 0.5) * (1 + floor(rnd(mx, my, 63) * 3))
    return smoothstep(e, 0.02, 0.085), 1 + mx + 20 * my, e, shades[k], (((p - cx + 7.5) % 5) - 2.5, ((q - cy + 7.794) % 5.19615) - 2.598)
t    = lay()
r, a, b = tile_random(t.id, seed=424).value, tile_random(t.id, seed=466).value, tile_random(t.id, seed=652).value
pool = fbm(freq=22, octaves=5, gain=0.56, seed=109)
d    = fine_detail(id=t.id, size=0.02, specks=0.3, pits=0.3, seed=63)
face = t.height.smoothstep(0.02, 0.2)
bare = (1.05 - t.height + 0.8 * fbm(freq=70, octaves=5, gain=0.7, seed=873) - 1.12 + chips).smoothstep(0, 0.06) * face * min(1, 20 * chips)
glaze = t.kind_color * (1 + vary * (1.5 * r - 0.75) + 0.6 * (pool - 0.5)) * (0.75 + 0.5 * d.tone)
clay  = mix("#a8694a", "#c99a78", d.tone)
grout = mix("#8f887a", "#b9b2a3", fbm(freq=96, octaves=4, gain=0.8, seed=883))
lean  = 0.2 * (t.uv.x * (a - 0.5) + t.uv.y * (b - 0.5))
material(relief=0.008, tile_size=0.7, base=surface(albedo=mix(grout, mix(glaze, clay, bare), face),
    roughness=mix(0.9, mix(0.07 + 0.16 * pool + 0.05 * r, 0.85, bare), face),
    height=0.6 * t.height + (4 * lean + 0.12 * r) * face + 0.05 * pool + 0.03 * d.height - 0.06 * bare))
