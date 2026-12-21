import 'package:flutter/material.dart';
import '../../../utils/phone_utils.dart';
import '../../../utils/utils.dart';
import '../../clients/widgets/image_with_fallback.dart';
import '../../cliente/widgets/home/home_estilo.dart';
import 'prestamo_vista.dart';

/// Aviso corto abajo; en rojo si algo salió mal.
void avisarPrestamo(BuildContext context, String texto, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(texto, style: const TextStyle(color: Colors.white)),
        backgroundColor: error
            ? const Color(0xFFB91C1C)
            : const Color(0xFF15803D),
      ),
    );
}

IconData iconoPrestamo(String tipo) => switch (tipo) {
  'evento' => Icons.event_outlined,
  'proveedor' => Icons.business_outlined,
  _ => Icons.person_outline,
};

/// Foto del cliente o sus iniciales; en los demás préstamos, un ícono.
class PrestamoFoto extends StatelessWidget {
  final String nombre;
  final String? foto;

  /// null = sin ícono: van las iniciales.
  final IconData? icono;
  final double lado;

  const PrestamoFoto({
    super.key,
    required this.nombre,
    this.foto,
    this.icono,
    this.lado = 48,
  });

  PrestamoFoto.de(PrestamoVista prestamo, {super.key, this.lado = 48})
    : nombre = prestamo.nombre,
      foto = prestamo.foto,
      icono = prestamo.tipo == 'cliente' ? null : iconoPrestamo(prestamo.tipo);

  @override
  Widget build(BuildContext context) {
    final acento = HomeEstilo.acento(context);
    final iniciales = nombre
        .trim()
        .split(RegExp(r'\s+'))
        .where((palabra) => palabra.isNotEmpty)
        .take(2)
        .map((palabra) => palabra.characters.first.toUpperCase())
        .join();
    final sinFoto = Center(
      child: icono != null
          ? Icon(icono, size: lado * 0.5, color: acento)
          : Text(
              iniciales,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: lado * 0.36,
                fontWeight: FontWeight.w700,
                color: acento,
              ),
            ),
    );
    final urls = ImageUtils.buildMultipleImageUrls(foto ?? '');

    return Container(
      width: lado,
      height: lado,
      decoration: BoxDecoration(
        color: acento.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(lado / 4),
      ),
      clipBehavior: Clip.antiAlias,
      child: urls.isEmpty
          ? sinFoto
          : ImageWithFallback(
              key: ValueKey(foto),
              urls: urls,
              width: lado,
              height: lado,
              fit: BoxFit.cover,
              fallbackWidget: sinFoto,
              loadingWidget: sinFoto,
            ),
    );
  }
}

/// Un teléfono con los botones para llamar y escribir.
class PrestamoTelefono extends StatelessWidget {
  final String telefono;

  const PrestamoTelefono(this.telefono, {super.key});

  @override
  Widget build(BuildContext context) {
    final acento = HomeEstilo.acento(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            telefono,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
        ),
        IconButton(
          onPressed: () => PhoneUtils.llamarCliente(context, telefono),
          tooltip: 'Llamar',
          icon: Icon(Icons.phone_outlined, color: acento),
        ),
        IconButton(
          onPressed: () => PhoneUtils.enviarWhatsApp(context, telefono),
          tooltip: 'WhatsApp',
          icon: Icon(Icons.chat_outlined, color: acento),
        ),
      ],
    );
  }
}

/// Ícono chico y un texto al lado.
class PrestamoDato extends StatelessWidget {
  final IconData icono;
  final String texto;
  final Color? color;
  final int lineas;

  const PrestamoDato(
    this.icono,
    this.texto, {
    super.key,
    this.color,
    this.lineas = 2,
  });

  @override
  Widget build(BuildContext context) {
    final tono = color ?? HomeEstilo.textoSuave(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icono, size: 16, color: tono),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              texto,
              maxLines: lineas,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                color: tono,
                fontWeight: color == null ? null : FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Cantidades una al lado de la otra: nombre arriba, número abajo.
class PrestamoCuenta extends StatelessWidget {
  final List<(String, int, Color?)> cantidades;

  const PrestamoCuenta(this.cantidades, {super.key});

  static Color naranja(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFFFBBF24)
      : const Color(0xFFB45309);

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (i, (nombre, cantidad, color)) in cantidades.indexed) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                nombre,
                style: TextStyle(
                  fontSize: 13,
                  color: HomeEstilo.textoSuave(context),
                ),
              ),
              Text(
                '$cantidad',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ],
    ],
  );
}
