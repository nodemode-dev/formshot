# Star sapphires, 6 cm across: smooth domed stones in blue, violet, pink and grey, each with a six-rayed star of light, in dark silver

star = 0.65        # brightness of the star
@pixel(units=4, out="high id ray z")
def cab(x, y):
    best, who, ry, zz = 0, 0, 0, 9
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 8) % 4, (j + 8) % 4
            me = 1 + u + 4 * v
            px, py = x - i - 0.5 - 0.06 * (rnd(u, v, 3723) - 0.5), y - j - 0.5 - 0.06 * (rnd(u, v, 3724) - 0.5)
            a = 0.7 * (rnd(u, v, 3721) - 0.5)
            qx, qy = px * cos(a) + py * sin(a), py * cos(a) - px * sin(a)
            z = hypot(qx / 0.4, qy / 0.47)
            if z < zz:
                zz, who = z, me
                best = sqrt(max(1 - z * z, 0))
                sx, sy = qx - 0.05 * (rnd(u, v, 3722) - 0.3), qy + 0.06
                ry = 0
                for q in range(3):
                    b = 1.0472 * q + 0.5
                    e = abs(sx * cos(b) + sy * sin(b) + 0.22 * sx * sy * (q - 1))
                    ry = max(ry, exp(0 - e * 42) * (1 - 0.75 * min(z, 1)) + 0.4 * exp(0 - e * 14) * (1 - min(z, 1)))
                ry = ry + 0.6 * exp(0 - hypot(sx, sy) * 16)
    return best, who, ry, zz
c = cab()
own = tile_random(c.id, seed=3728).value
d = fine_detail(size=0.02, specks=0.15, pits=0.01, seed=3729)
silk = aniso_noise(scale=(90, 90), octaves=3, seed=3730)
veil = fbm(freq=8, octaves=6, gain=0.55, seed=3731)
gem = (1 - c.z).smoothstep(0, 0.02)
rim = (0.13 - abs(c.z - 1.1)).smoothstep(0, 0.05)
hue = ramp(own, [(0, "#2a4a9d"), (0.35, "#4a5fb8"), (0.5, "#6a4a9c"), (0.66, "#b0527f"), (0.82, "#6d7a88"), (0.94, "#2f6f86")], interpolation="constant")
body = hue * (0.6 + 0.35 * c.high + 0.35 * veil + 0.12 * silk)
body = mix(body, "#eef0f0", (star * 1.25 * c.ray).clamp() * 0.9)
silver = mix("#7d7c7a", "#c9c8c4", (0.7 * rim + 0.4 * veil).clamp())
stone = mix(silver, body, gem) * (0.9 + 0.2 * d.tone)
material(relief=0.07, tile_size=0.06, base=surface(albedo=stone, roughness=mix(0.3 + 0.15 * veil, 0.06, gem), height=0.2 + 0.7 * c.high * gem + 0.22 * rim + 0.02 * d.height * (1 - gem), metallic=1 - gem))
