import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../widgets/reproductor_video.dart';

/// Cámara para leer el código QR de un sitio del centro durante la guía de
/// la visita. Si el QR lleva un vídeo, se ve aquí mismo; si lleva otra
/// dirección, se puede abrir; si lleva texto, se enseña.
class EscanearQrPage extends StatefulWidget {
  const EscanearQrPage({super.key});

  @override
  State<EscanearQrPage> createState() => _EscanearQrPageState();
}

class _EscanearQrPageState extends State<EscanearQrPage> {
  final _camara = MobileScannerController();
  String? _leido;

  @override
  void dispose() {
    _camara.dispose();
    super.dispose();
  }

  void _alDetectar(BarcodeCapture captura) {
    if (_leido != null) return;
    final valor = captura.barcodes
        .map((b) => b.rawValue)
        .whereType<String>()
        .firstOrNull;
    if (valor == null || valor.trim().isEmpty) return;
    setState(() => _leido = valor.trim());
    _camara.stop();
  }

  void _otroQr() {
    setState(() => _leido = null);
    _camara.start();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: Text(
          'Escanear QR',
          style: TextStyle(color: p.primary, fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: _leido == null ? _vistaCamara(p) : _vistaLeido(p, _leido!),
        ),
      ),
    );
  }

  Widget _vistaCamara(AppPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Pon el código QR delante de la cámara',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: context.letra(Letra.destacado),
            fontWeight: FontWeight.w800,
            color: p.textDark,
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: MobileScanner(
              controller: _camara,
              onDetect: _alDetectar,
              errorBuilder: (context, error) => Center(
                child: Text(
                  'No se puede usar la cámara.',
                  style: TextStyle(fontSize: context.letra(Letra.normal)),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _vistaLeido(AppPalette p, String valor) {
    final uri = Uri.tryParse(valor);
    final esEnlace =
        uri != null && (uri.scheme == 'http' || uri.scheme == 'https');
    final esVideo =
        esEnlace &&
        RegExp(r'\.(mp4|webm|mov)(\?|$)', caseSensitive: false).hasMatch(valor);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (esVideo)
          Expanded(child: ReproductorVideoWidget(url: valor))
        else
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.qr_code_2,
                    size: context.medida(96),
                    color: p.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    esEnlace ? 'Este QR tiene un enlace.' : valor,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: context.letra(Letra.destacado),
                      fontWeight: FontWeight.w800,
                      color: p.textDark,
                    ),
                  ),
                  if (esEnlace) ...[
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => launchUrl(uri),
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('Abrir'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _otroQr,
          icon: const Icon(Icons.qr_code_scanner),
          label: const Text('Escanear otro QR'),
          style: OutlinedButton.styleFrom(
            minimumSize: Size.fromHeight(context.medida(60)),
          ),
        ),
      ],
    );
  }
}
