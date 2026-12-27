"""A small QR code encoder: bytes, error correction M, versions 1 to 6. Standard library only."""
# version: (data codewords, error codewords in a block, blocks)
SIZES = {1: (16, 10, 1), 2: (28, 16, 1), 3: (44, 26, 1), 4: (64, 18, 2), 5: (86, 24, 2), 6: (108, 16, 4)}

EXP, LOG = [0] * 512, [0] * 256
v = 1
for i in range(255):
    EXP[i], LOG[v] = v, i
    v = v << 1 ^ (0x11D if v & 128 else 0)
EXP[255:] = EXP[:257]


def mul(a, b):
    return EXP[LOG[a] + LOG[b]] if a and b else 0


def correction(data, n):
    gen = [1]
    for i in range(n):
        gen = [a ^ mul(b, EXP[i]) for a, b in zip(gen + [0], [0] + gen)]
    rest = list(data) + [0] * n
    for i in range(len(data)):
        k = rest[i]
        for j, g in enumerate(gen):
            rest[i + j] ^= mul(g, k)
    return rest[-n:]


def bch(value, poly, bits):
    r = value << bits
    while r.bit_length() > bits:
        r ^= poly << r.bit_length() - poly.bit_length()
    return value << bits | r


def matrix(text):
    raw = text.encode()
    version = next(v for v, (n, _, _) in SIZES.items() if len(raw) + 2 <= n)
    total, ec, blocks = SIZES[version]
    bits = f"0100{len(raw):08b}" + "".join(f"{b:08b}" for b in raw) + "0000"
    bits = bits[:total * 8].ljust(-(-len(bits) // 8) * 8, "0")
    data = [int(bits[i:i + 8], 2) for i in range(0, len(bits), 8)]
    data += [(0xEC, 0x11)[i % 2] for i in range(total - len(data))]
    size = total // blocks
    parts = [data[i * size:(i + 1) * size] for i in range(blocks)]
    checks = [correction(p, ec) for p in parts]
    stream = [p[i] for i in range(size) for p in parts] + [c[i] for i in range(ec) for c in checks]

    n = 17 + 4 * version
    m = [[None] * n for _ in range(n)]

    def box(r, c, w):
        for y in range(-1, w + 1):
            for x in range(-1, w + 1):
                if 0 <= r + y < n and 0 <= c + x < n:
                    d = max(abs(y - w // 2), abs(x - w // 2))
                    m[r + y][c + x] = int(d != w // 2 - 1 and d <= w // 2)

    if version > 1:
        r = c = n - 9
        box(r, c, 5)
        for y in range(5):   # the quiet line round a finder does not belong here
            for x in range(5):
                m[r + y][c + x] = int(max(abs(y - 2), abs(x - 2)) != 1)
        for k in range(-1, 6):
            for y, x in ((r - 1, c + k), (r + 5, c + k), (r + k, c - 1), (r + k, c + 5)):
                m[y][x] = None
    for r, c in ((0, 0), (0, n - 7), (n - 7, 0)):
        box(r, c, 7)
    for i in range(8, n - 8):
        m[6][i] = m[i][6] = 1 - i % 2
    m[n - 8][8] = 1
    fmt = bch(0b00000, 0x537, 10) ^ 0x5412   # level M, mask 0
    spots = [(8, i) for i in range(6)] + [(8, 7), (8, 8), (7, 8)] + [(i, 8) for i in range(5, -1, -1)]
    again = [(n - 1 - i, 8) for i in range(7)] + [(8, n - 8 + i) for i in range(8)]
    for i in range(15):
        bit = fmt >> 14 - i & 1
        for y, x in (spots[i], again[i]):
            m[y][x] = bit
    flow = iter("".join(f"{b:08b}" for b in stream))
    x, up = n - 1, True
    while x > 0:
        x -= x == 6
        for y in range(n - 1, -1, -1) if up else range(n):
            for c in (x, x - 1):
                if m[y][c] is None:
                    m[y][c] = int(next(flow, "0")) ^ ((y + c) % 2 == 0)
        x, up = x - 2, not up
    return m


def svg(text, label):
    m = matrix(text)
    n = len(m)
    path = "".join(f"M{x} {y}h1v1h-1z" for y, row in enumerate(m) for x, v in enumerate(row) if v)
    return (f'<svg class="qr" viewBox="-4 -4 {n + 8} {n + 8}" role="img" aria-label="{label}" shape-rendering="crispEdges">'
            f'<path fill="#fff" d="M-4-4h{n + 8}v{n + 8}h-{n + 8}z"/><path fill="#1c1418" d="{path}"/></svg>')
