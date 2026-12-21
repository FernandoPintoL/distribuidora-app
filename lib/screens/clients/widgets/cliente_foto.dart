import 'package:flutter/material.dart';
import '../../../models/models.dart';
import '../../../utils/utils.dart';
import '../../cliente/widgets/home/home_estilo.dart';
import 'image_with_fallback.dart';

/// Foto del cliente o, si no tiene o no carga, sus iniciales.
class ClienteFoto extends StatelessWidget {
  final Client client;
  final double lado;

  /// Colores de las iniciales; por defecto, los de una tarjeta.
  final Color? fondo;
  final Color? letra;

  const ClienteFoto(
    this.client, {
    super.key,
    this.lado = 48,
    this.fondo,
    this.letra,
  });

  String get _iniciales => client.nombre
      .trim()
      .split(RegExp(r'\s+'))
      .where((palabra) => palabra.isNotEmpty)
      .take(2)
      .map((palabra) => palabra.characters.first.toUpperCase())
      .join();

  @override
  Widget build(BuildContext context) {
    final acento = HomeEstilo.acento(context);
    final iniciales = Center(
      child: Text(
        _iniciales,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontSize: lado * 0.36,
          fontWeight: FontWeight.w700,
          color: letra ?? acento,
        ),
      ),
    );
    final foto = client.fotoPerfil ?? '';
    final urls = ImageUtils.buildMultipleImageUrls(foto);

    return Container(
      width: lado,
      height: lado,
      decoration: BoxDecoration(
        color: fondo ?? acento.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(lado / 4),
      ),
      clipBehavior: Clip.antiAlias,
      child: urls.isEmpty
          ? iniciales
          : ImageWithFallback(
              key: ValueKey(foto),
              urls: urls,
              width: lado,
              height: lado,
              fit: BoxFit.cover,
              fallbackWidget: iniciales,
              loadingWidget: iniciales,
            ),
    );
  }
}

/// Muestra una foto del servidor a pantalla completa, con zoom.
Future<void> verFotoCompleta(BuildContext context, String foto) {
  return showDialog(
    context: context,
    useSafeArea: false,
    builder: (dialogo) {
      final pantalla = MediaQuery.sizeOf(dialogo);
      return Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            InteractiveViewer(
              maxScale: 4,
              child: ImageWithFallback(
                urls: ImageUtils.buildMultipleImageUrls(foto),
                width: pantalla.width,
                height: pantalla.height,
                fit: BoxFit.contain,
                fallbackWidget: const Center(
                  child: Text(
                    'No se pudo cargar la foto',
                    style: TextStyle(fontSize: 15, color: Colors.white70),
                  ),
                ),
                loadingWidget: const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  onPressed: () => Navigator.pop(dialogo),
                  tooltip: 'Cerrar',
                  style: IconButton.styleFrom(backgroundColor: Colors.black54),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}
