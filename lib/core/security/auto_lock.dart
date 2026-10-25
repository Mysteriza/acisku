/// Aturan kapan aplikasi perlu dikunci lagi setelah pengguna meninggalkannya.
///
/// Dipisah dari widget supaya bisa diuji tanpa menunggu jam dinding atau
/// memalsukan siklus hidup aplikasi.
bool perluKunciUlang({
  required Duration jeda,
  required DateTime keluarPada,
  required DateTime kembaliPada,
}) {
  // Setelan "Segera" berarti tidak ada tenggang sama sekali.
  if (jeda <= Duration.zero) return true;
  return kembaliPada.difference(keluarPada) >= jeda;
}
