import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Abre el punto en Google Maps (la app o, si no está, el navegador).
Future<void> abrirEnMapa(
  BuildContext context,
  double latitud,
  double longitud,
) async {
  final avisos = ScaffoldMessenger.of(context);
  var abierto = false;
  try {
    abierto = await launchUrl(
      Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=$latitud,$longitud',
      ),
      mode: LaunchMode.externalApplication,
    );
  } catch (e) {
    debugPrint('❌ Error al abrir el mapa: $e');
  }
  if (!abierto) {
    avisos.showSnackBar(
      const SnackBar(content: Text('No se pudo abrir el mapa')),
    );
  }
}
