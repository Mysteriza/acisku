"""Menghasilkan seluruh aset launcher Android dari satu berkas sumber.

Jalankan ulang setiap kali logo berubah:

    python tool/generate_icons.py

Sumber: kartu hijau berlatar transparan. Setiap ukuran dipotong ke batas alpha
lebih dulu supaya logo benar-benar di tengah, bukan mengikuti padding asli.
"""

from pathlib import Path

from PIL import Image

SUMBER = Path(r"%USERPROFILE%\Pictures\Acisku Icons\Green Wallet Growth Icon.png")
AKAR = Path(__file__).resolve().parents[1]
RES = AKAR / "android" / "app" / "src" / "main" / "res"

# Latar krem hangat dari DESIGN.md.
LATAR = (0xFB, 0xF8, 0xF2, 255)

LEGACY = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
ADAPTIVE = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}


def potong(im: Image.Image) -> Image.Image:
    kotak = im.getchannel("A").getbbox()
    return im.crop(kotak) if kotak else im


def tempel(logo: Image.Image, kanvas: int, rasio: float, latar) -> Image.Image:
    dasar = Image.new("RGBA", (kanvas, kanvas), latar)
    sisi = max(1, round(kanvas * rasio))
    skala = logo.resize((sisi, sisi), Image.LANCZOS)
    geser = (kanvas - sisi) // 2
    dasar.alpha_composite(skala, (geser, geser))
    return dasar


def main() -> None:
    if not SUMBER.exists():
        raise SystemExit(f"Sumber tidak ditemukan: {SUMBER}")

    logo = potong(Image.open(SUMBER).convert("RGBA"))

    for kepadatan, ukuran in LEGACY.items():
        folder = RES / f"mipmap-{kepadatan}"
        folder.mkdir(parents=True, exist_ok=True)
        tempel(logo, ukuran, 0.86, LATAR).save(folder / "ic_launcher.png")

    for kepadatan, ukuran in ADAPTIVE.items():
        folder = RES / f"mipmap-{kepadatan}"
        folder.mkdir(parents=True, exist_ok=True)
        # 0,60 dari 108dp berada di dalam safe zone 66% adaptive icon.
        tempel(logo, ukuran, 0.60, (0, 0, 0, 0)).save(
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
        '    <color name="ic_launcher_background">#FBF8F2</color>\n'
        '    <color name="latar_aplikasi">#FBF8F2</color>\n'
        "</resources>\n",
        encoding="utf-8",
    )

    values_night = RES / "values-night"
    values_night.mkdir(parents=True, exist_ok=True)
    (values_night / "colors.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        "<resources>\n"
        '    <color name="ic_launcher_background">#FBF8F2</color>\n'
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

    print("Aset launcher dibuat.")
    for kepadatan in LEGACY:
        print(f"  mipmap-{kepadatan}: legacy {LEGACY[kepadatan]}px, foreground {ADAPTIVE[kepadatan]}px")


if __name__ == "__main__":
    main()
