"""
create_icon.py
Run this once before building:  python3 create_icon.py

Generates resources/drawables/launcher_icon.png —
a 70x70 green ring on black background (no Pillow required;
uses only Python stdlib struct + zlib).
"""

import struct, zlib, math, os

W, H = 70, 70

def png(filename, width, height, pixels):
    """Write an RGB PNG from a list of (r,g,b) tuples, row-major."""
    def chunk(tag, data):
        c = tag + data
        return struct.pack('>I', len(data)) + c + struct.pack('>I', zlib.crc32(c) & 0xFFFFFFFF)

    ihdr = chunk(b'IHDR', struct.pack('>IIBBBBB', width, height, 8, 2, 0, 0, 0))

    raw = b''
    for row in range(height):
        raw += b'\x00'                          # filter = None
        for col in range(width):
            r, g, b = pixels[row * width + col]
            raw += bytes([r, g, b])

    idat = chunk(b'IDAT', zlib.compress(raw, 9))
    iend = chunk(b'IEND', b'')

    with open(filename, 'wb') as f:
        f.write(b'\x89PNG\r\n\x1a\n' + ihdr + idat + iend)

cx, cy = W / 2.0, H / 2.0
outer, inner, dot = 32.0, 25.0, 6.0

pixels = []
for row in range(H):
    for col in range(W):
        dx = col - cx + 0.5
        dy = row - cy + 0.5
        dist = math.sqrt(dx * dx + dy * dy)

        if dist <= dot:                         # centre dot — bright green
            pixels.append((0x44, 0xFF, 0x44))
        elif dist <= inner:                     # inner black fill
            pixels.append((0x00, 0x00, 0x00))
        elif dist <= outer:                     # outer green ring
            pixels.append((0x44, 0xFF, 0x44))
        else:                                   # background — black
            pixels.append((0x00, 0x00, 0x00))

out = os.path.join(os.path.dirname(__file__),
                   'resources', 'drawables', 'launcher_icon.png')
png(out, W, H, pixels)
print("Created:", out)
