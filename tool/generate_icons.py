"""Menghasilkan seluruh aset launcher Android dari satu berkas sumber.

Jalankan ulang setiap kali logo berubah:

    python tool/generate_icons.py

Sumber: kartu hijau berlatar transparan. Setiap ukuran dipotong ke batas alpha
lebih dulu supaya logo benar-benar di tengah, bukan mengikuti padding asli.
"""

from pathlib import Path

from PIL import Image, ImageDraw

SUMBER = Path(r"%USERPROFILE%\Pictures\Acisku Icons\Green Wallet Growth Icon.png")
AKAR = Path(__file__).resolve().parents[1]
RES = AKAR / "android" / "app" / "src" / "main" / "res"

# Latar putih sesuai permintaan: lingkaran putih di belakang logo.
LATAR = (0xFF, 0xFF, 0xFF, 255)

LEGACY = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
ADAPTIVE = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}

# Area yang benar-benar terlihat setelah mask launcher kira-kira 66% kanvas.
# 0,54 menyisakan terlalu banyak putih, jadi logo dinaikkan sampai mendekati
# tepi area terlihat; sudut artwork yang terpotong mengikuti bentuk mask.
RASIO_LOGO = 0.72
RASIO_LEGACY = 0.80
RASIO_SUDUT = 0.22


def kotak_putih(kanvas: int) -> Image.Image:
    """Kotak putih penuh bersudut tumpul, pengganti lingkaran."""
    im = Image.new("RGBA", (kanvas, kanvas), (0, 0, 0, 0))
    ImageDraw.Draw(im).rounded_rectangle(
        (0, 0, kanvas - 1, kanvas - 1),
        radius=round(kanvas * RASIO_SUDUT),
        fill=(255, 255, 255, 255),
    )
    return im


def pusat_massa_alpha(im: Image.Image) -> tuple[float, float]:
    """Titik berat alpha, bukan titik tengah kotak pembatas."""
    lebar, tinggi = im.size
    data = im.getchannel("A").load()
    total = 0
    jumlah_x = 0
    jumlah_y = 0
    for y in range(tinggi):
        for x in range(lebar):
            nilai = data[x, y]
            if nilai:
                total += nilai
                jumlah_x += x * nilai
                jumlah_y += y * nilai
    if not total:
        return (lebar / 2, tinggi / 2)
    return (jumlah_x / total, jumlah_y / total)


def potong(im: Image.Image) -> Image.Image:
    kotak = im.getchannel("A").getbbox()
    return im.crop(kotak) if kotak else im


def tempel(logo: Image.Image, kanvas: int, rasio: float, latar) -> Image.Image:
    """Tempel logo sehingga pusat massa alphanya jatuh tepat di tengah."""
    if isinstance(latar, Image.Image):
        dasar = latar.convert("RGBA").copy()
    else:
        dasar = Image.new("RGBA", (kanvas, kanvas), latar)
    sisi = max(1, round(kanvas * rasio))
    skala = logo.resize((sisi, sisi), Image.LANCZOS)

    cx, cy = pusat_massa_alpha(skala)
    kiri = round(kanvas / 2 - cx)
    atas = round(kanvas / 2 - cy)
    kiri = min(max(kiri, 0), kanvas - sisi)
    atas = min(max(atas, 0), kanvas - sisi)

    dasar.alpha_composite(skala, (kiri, atas))
    return dasar


def main() -> None:
    if not SUMBER.exists():
        raise SystemExit(f"Sumber tidak ditemukan: {SUMBER}")

    logo = potong(Image.open(SUMBER).convert("RGBA"))

    for kepadatan, ukuran in LEGACY.items():
        folder = RES / f"mipmap-{kepadatan}"
        folder.mkdir(parents=True, exist_ok=True)
        tempel(logo, ukuran, RASIO_LEGACY, kotak_putih(ukuran)).save(
            folder / "ic_launcher.png"
        )

    for kepadatan, ukuran in ADAPTIVE.items():
        folder = RES / f"mipmap-{kepadatan}"
        folder.mkdir(parents=True, exist_ok=True)
        tempel(logo, ukuran, RASIO_LOGO, (0, 0, 0, 0)).save(
            folder / "ic_launcher_foreground.png"
        )

    anydpi = RES / "mipmap-anydpi-v26"
    anydpi.mkdir(parents=True, exist_ok=True)
    (anydpi / "ic_launcher.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ic_launcher_background" />\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
        '    <monochrome android:drawable="@mipmap/ic_launcher_foreground" />\n'
        "</adaptive-icon>\n",
        encoding="utf-8",
    )

    values = RES / "values"
    values.mkdir(parents=True, exist_ok=True)
    (values / "colors.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        "<resources>\n"
        '    <color name="ic_launcher_background">#FFFFFF</color>\n'
        '    <color name="latar_aplikasi">#FBF8F2</color>\n'
        "</resources>\n",
        encoding="utf-8",
    )

    values_night = RES / "values-night"
    values_night.mkdir(parents=True, exist_ok=True)
    (values_night / "colors.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        "<resources>\n"
        '    <color name="ic_launcher_background">#FFFFFF</color>\n'
        '    <color name="latar_aplikasi">#0C1512</color>\n'
        "</resources>\n",
        encoding="utf-8",
    )

    branding = AKAR / "assets" / "branding"
    branding.mkdir(parents=True, exist_ok=True)
    tempel(logo, 512, 0.92, (0, 0, 0, 0)).save(branding / "logo.png")

    toko = AKAR / "assets" / "store"
    toko.mkdir(parents=True, exist_ok=True)
    tempel(logo, 512, 0.86, LATAR).convert("RGB").save(
        toko / "ic_launcher_512.png"
    )

    # Pratinjau seperti tampil di homescreen: ikon legacy di dalam topeng
    # lingkaran, supaya ukuran dan posisinya bisa diperiksa tanpa memasang APK.
    pratinjau = Image.new("RGBA", (256, 256), (18, 26, 22, 255))
    ikon = Image.open(RES / "mipmap-xxxhdpi" / "ic_launcher.png").convert("RGBA")
    ikon = ikon.resize((216, 216), Image.LANCZOS)
    topeng = Image.new("L", (216, 216), 0)
    ImageDraw.Draw(topeng).ellipse((0, 0, 215, 215), fill=255)
    pratinjau.paste(ikon, (20, 20), topeng)
    pratinjau.save(branding / "preview_ikon.png")

    print("Aset launcher dibuat.")
    for kepadatan in LEGACY:
        print(f"  mipmap-{kepadatan}: legacy {LEGACY[kepadatan]}px, foreground {ADAPTIVE[kepadatan]}px")


if __name__ == "__main__":
    main()
