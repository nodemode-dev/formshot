# Zellige of woven ribbons, 70 cm across: broad bands of green and honey glaze pass over and under each other round small black squares
vary  = 0.32       # how much one piece differs from the next
chips = 0.35       # bare clay along the edges
shades = ["#2a2a2e", "#1e6e52", "#c9922f"]
@pixel(units=8, out="height id edge kind_color uv")
def lay(x, y):
    u, v = (x + y) * 0.5, (x - y) * 0.5
    i, j = floor(u), floor(v)
    a, b = u - i - 0.5, v - j - 0.5
    up = (i + j + 16) % 2
    w = 0.31
    if up:
        a, b = b, a
    k, cu, cv, e = 0, i + 0.5, j + 0.5, 0
    if abs(a) < w:
        e = w - abs(a)
        k = 1 + up
        e = min(e, 1 - w - abs(b))
    elif abs(b) < w:
        k = 2 - up
        e = min(w - abs(b), abs(a) - w)
        cu, cv = cu + (1 - up) * sign(a), cv + up * sign(a)
    else:
        e = min(abs(a) - w, abs(b) - w)
        if up:
            a, b = b, a
        cu, cv = cu + 0.5 * sign(a), cv + 0.5 * sign(b)
    cx, cy = cu + cv, cu - cv
    me = 1 + (round(cx) + 32) % 8 + 8 * ((round(cy) + 32) % 8)
    return smoothstep(e, 0.014, 0.06), me + 64 * k, e, shades[k], (((x - cx + 12) % 8) - 4, ((y - cy + 12) % 8) - 4)
t    = lay()
r, a, b = tile_random(t.id, seed=314).value, tile_random(t.id, seed=160).value, tile_random(t.id, seed=14).value
pool = fbm(freq=22, octaves=5, gain=0.56, seed=699)
d    = fine_detail(id=t.id, size=0.02, specks=0.3, pits=0.3, seed=465)
face = t.height.smoothstep(0.02, 0.2)
bare = (1.05 - t.height + 0.8 * fbm(freq=70, octaves=5, gain=0.7, seed=503) - 1.12 + chips).smoothstep(0, 0.06) * face * min(1, 20 * chips)
glaze = t.kind_color * (1 + vary * (1.5 * r - 0.75) + 0.6 * (pool - 0.5)) * (0.75 + 0.5 * d.tone)
clay  = mix("#a8694a", "#c99a78", d.tone)
grout = mix("#8f887a", "#b9b2a3", fbm(freq=96, octaves=4, gain=0.8, seed=469))
lean  = 0.18 * (t.uv.x * (a - 0.5) + t.uv.y * (b - 0.5))
material(relief=0.008, tile_size=0.7, base=surface(albedo=mix(grout, mix(glaze, clay, bare), face),
    roughness=mix(0.9, mix(0.07 + 0.16 * pool + 0.05 * r, 0.85, bare), face),
    height=0.6 * t.height + (4 * lean + 0.12 * r) * face + 0.05 * pool + 0.03 * d.height - 0.06 * bare))
