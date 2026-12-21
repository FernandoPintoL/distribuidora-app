import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Utilidades para llamadas telefónicas y WhatsApp
class PhoneUtils {
  /// Llamar a un teléfono usando la app nativa
  static Future<void> llamarCliente(BuildContext context, String? telefono) =>
      _abrir(
        context,
        telefono,
        (numero) => Uri(scheme: 'tel', path: numero),
        error: 'No se pudo realizar la llamada',
      );

  /// Enviar WhatsApp a un número
  static Future<void> enviarWhatsApp(BuildContext context, String? telefono) =>
      _abrir(
        context,
        telefono,
        (numero) => Uri.parse('https://wa.me/${numeroWhatsApp(numero)}'),
        error: 'No se pudo abrir WhatsApp',
      );

  /// El número con código de país y sin signos, como lo pide WhatsApp.
  static String numeroWhatsApp(String telefono) {
    final numero = telefono.replaceAll(RegExp(r'\D'), '');
    // Sin código de país es un número de Bolivia
    return telefono.trim().startsWith('+') || numero.startsWith('591')
        ? numero
        : '591$numero';
  }

  static Future<void> _abrir(
    BuildContext context,
    String? telefono,
    Uri Function(String numero) enlace, {
    required String error,
  }) async {
    // Al volver de la otra app, la pantalla puede haberse cerrado
    final avisos = ScaffoldMessenger.of(context);
    void avisar(String mensaje) =>
        avisos.showSnackBar(SnackBar(content: Text(mensaje)));

    final numero = telefono?.trim() ?? '';
    if (numero.isEmpty) {
      avisar('No hay teléfono disponible');
      return;
    }
    var abierto = false;
    try {
      abierto = await launchUrl(
        enlace(numero),
        mode: LaunchMode.externalApplication,
      );
    } catch (e) {
      debugPrint('❌ $error: $e');
    }
    if (!abierto) avisar(error);
  }
}
