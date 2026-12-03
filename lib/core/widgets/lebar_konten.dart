import 'package:material_ui/material_ui.dart';

/// Membatasi lebar konten pada layar lebar.
///
/// Di HP biasa widget ini tidak berpengaruh. Di tablet dan layar lipat, konten
/// berhenti melebar di [maks] dan berada di tengah, sehingga baris teks tidak
/// membentang sepanjang 1000dp dan tombol tidak terpisah jauh.
class LebarKonten extends StatelessWidget {
  const LebarKonten({super.key, required this.child, this.maks = 640});

  final Widget child;
  final double maks;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maks),
        child: child,
      ),
    );
  }
}
