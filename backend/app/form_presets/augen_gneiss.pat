# Augen gneiss, 80 cm across: pale feldspar eyes with dark mica flowing round them like water round stones

rosy = 0.5         # pink in the eyes
@pixel(units=7, out="inside id flow")
def eyes(x, y):
    best, who, t = -9, 0, y
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 14) % 7, (j + 14) % 7
            if rnd(u, v, 128) < 0.72:
                me = 1 + u + 7 * v
                px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 125) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 126) - 0.5)
                l, w = 0.26 + 0.34 * rnd(u, v, 121), 0.09 + 0.15 * rnd(u, v, 122)
                py -= 0.1 * px * (rnd(u, v, 123) - 0.5)
                t -= sign(py) * w * 0.95 * exp(-px * px / (l * l * 1.1)) * exp(-abs(py) / (1.7 * w)) * min(1, abs(py) * 14)
                e = 1 - pow(abs(px) / l, 1.5) - pow(abs(py) / w, 1.6) + 0.35 * fbm(x, y, 0.25, 0.12, 124, 4)
                if e > best:
                    best, who = e, me
    return best, who, t
e = eyes()
@pixel(units=7, out="lam grit")
def mica(x, y, t):
    return noise(x, t, 2.6, 0.12, 131) + 0.7 * noise(x, t, 1.2, 0.05, 132), noise(x, t, 0.16, 0.03, 133)
m = mica(e.flow)
d = fine_detail(size=0.014, specks=0.5, pits=0.08, seed=134)
own = tile_random(e.id, seed=135).value
eye = e.inside.smoothstep(0, 0.12)
bed = ramp(0.5 + 0.42 * m.lam + 0.2 * m.grit, [(0.15, "#29292b"), (0.42, "#4b4947"), (0.6, "#7d7770"), (0.82, "#b3aaa0")])
pale = mix(mix("#d3cabd", "#b9b2a8", own), mix("#cf9f8c", "#dcb9a8", own), rosy)
stone = mix(bed, pale, eye) * (0.58 + 0.84 * d.tone)
material(relief=0.0012, tile_size=0.8, base=surface(albedo=stone, roughness=0.3 + 0.15 * d.tone + 0.08 * (1 - eye), height=0.5 + 0.12 * d.height + 0.05 * eye))
