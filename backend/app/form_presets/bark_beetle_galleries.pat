# Bark beetle galleries, 20 cm across: pale sapwood engraved by beetles: a mother tunnel with rows of larval tunnels fanning out like a comb

dust = 0.5         # bore dust left in the tunnels
depth = 0.5        # how deep it is, from flat to strong
@pixel(units=4, out="mother side end")
def tunnels(x, y):
    mo, si, en = 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x * 0.5) + m - 1, floor(y * 0.5) + n - 1
            a, b = (i + 2) % 2, (j + 2) % 2
            t = 0.5 * (rnd(a, b, 801) - 0.5) + 1.5708 * (1 if rnd(a, b, 802) < 0.8 else 0)
            dx = x - 2 * (i + 0.3 + 0.4 * rnd(a, b, 803) + 0.25 * (j % 2))
            dy = y - 2 * (j + 0.3 + 0.4 * rnd(a, b, 804))
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            v += 0.06 * noise(x, y, 0.7, 0.7, 805)
            half = 0.5 + 0.3 * rnd(a, b, 806)
            if abs(u) < half + 0.05:
                mo = max(mo, smoothstep(hypot(max(abs(u) - half, 0), v), 0.055, 0.035))
            far = 0.35 + 0.55 * rnd(a, b, 807)
            av = abs(v)
            if av > 0.03 and av < 1.15:
                un = u / (1 + 0.75 * av) + 0.04 * noise(x, y, 0.25, 0.5, 808) * av * 2
                q = un * 15
                k = round(q)
                len_k = far * (0.6 + 0.5 * rnd(k + 40, a + 2 * b + (4 if v > 0 else 0), 809)) + 0.15
                if abs(k) < half * 15 and av < len_k + 0.03:
                    w = 0.12 + 0.22 * av / len_k
                    g = smoothstep(abs(q - k), w + 0.06, w - 0.04) * smoothstep(av, len_k + 0.02, len_k - 0.01)
                    si = max(si, g)
                    en = max(en, g * smoothstep(av, len_k - 0.08, len_k - 0.02))
    return mo, si, en
t    = tunnels()
fib  = warp(aniso_noise(scale=(150, 6), octaves=5, gain=0.72, seed=810), amount=0.01, freq=3, seed=811)
stain = fbm(freq=3, octaves=6, gain=0.6, seed=812)
d    = fine_detail(size=0.02, specks=0.3, pits=0.2, cracks=0.3, seed=813)
wood = mix(mix("#b08d62", "#dcc299", fib), "#8f8878", stain.smoothstep(0.5, 0.75) * 0.6) * (0.68 + 0.6 * d.tone)
g    = max(t.mother, max(t.side, t.end))
fill = mix("#5e4029", "#a87f52", dust * d.tone.smoothstep(0.35, 0.7))
material(relief=0.024 * (0.5 + depth), tile_size=0.2, base=surface(albedo=mix(wood, fill, g * 0.88), roughness=0.72, height=0.75 + 0.06 * fib - 0.5 * t.mother - 0.38 * t.side * (1 - t.mother) - 0.15 * t.end + 0.15 * g * dust * d.tone + 0.02 * d.height))
