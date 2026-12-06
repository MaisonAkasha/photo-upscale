"""Check that an upscaled image is N times wider than the original (PNG or JPEG, standard library only).

  python tests/check_width.py <original> <result> <factor>
"""
import struct
import sys


def largeur(chemin):
    d = open(chemin, "rb").read()
    if d[:8] == b"\x89PNG\r\n\x1a\n":
        return struct.unpack(">I", d[16:20])[0]
    if d[:2] == b"\xff\xd8":  # JPEG: walk the segments up to a start-of-frame marker
        i = 2
        while i < len(d):
            if d[i] != 0xFF:
                i += 1
                continue
            m = d[i + 1]
            if m in (0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF):
                return struct.unpack(">H", d[i + 7:i + 9])[0]
            if m in (0xD8, 0x01) or 0xD0 <= m <= 0xD7:
                i += 2
                continue
            i += 2 + struct.unpack(">H", d[i + 2:i + 4])[0]
    if d[:4] == b"RIFF" and d[8:12] == b"WEBP":
        sys.exit("WebP width check not supported")
    sys.exit(f"unknown image format: {chemin}")


o, r, f = sys.argv[1], sys.argv[2], int(sys.argv[3])
wo, wr = largeur(o), largeur(r)
print(f"original {wo} px, result {wr} px, expected {wo * f} px")
sys.exit(0 if wr == wo * f else 1)
