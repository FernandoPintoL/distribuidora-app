import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// Con mala señal las calles tardan y el mapa parece roto: se avisa.
/// No ocupa lugar si la conexión anda bien.
class AvisoConexionMapa extends StatefulWidget {
  /// Mapa para mirar puntos, no para elegir uno.
  final bool soloMirar;

  const AvisoConexionMapa({super.key, required this.soloMirar});

  @override
  State<AvisoConexionMapa> createState() => _AvisoConexionMapaState();
}

enum _Conexion { lenta, sinRed }

class _AvisoConexionMapaState extends State<AvisoConexionMapa> {
  /// null mientras no se sabe o si la conexión anda bien.
  _Conexion? _conexion;

  @override
  void initState() {
    super.initState();
    _medir();
  }

  /// Una respuesta vacía de Google (pocos bytes) mide si la red responde.
  Future<void> _medir() async {
    final reloj = Stopwatch()..start();
    var respondio = false;
    try {
      final respuesta = await http
          .get(Uri.parse('https://www.google.com/generate_204'))
          .timeout(const Duration(seconds: 5));
      respondio = respuesta.statusCode < 400;
    } catch (_) {}
    if (!mounted) return;
    if (!respondio) {
      setState(() => _conexion = _Conexion.sinRed);
    } else if (reloj.elapsedMilliseconds > 1500) {
      setState(() => _conexion = _Conexion.lenta);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_conexion == null) return const SizedBox.shrink();
    final sinRed = _conexion == _Conexion.sinRed;
    final texto = sinRed
        ? 'Sin conexión: el mapa no puede mostrar las calles.'
        : 'Conexión lenta: las calles pueden tardar en aparecer.';
    final ayuda = widget.soloMirar
        ? 'Los puntos ya están en su lugar.'
        : 'Igual puedes tocar el mapa para marcar el punto.';

    return Material(
      color: Theme.of(context).cardColor,
      elevation: 3,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        child: Row(
          children: [
            Icon(
              sinRed
                  ? Icons.cloud_off_outlined
                  : Icons.signal_cellular_alt_1_bar,
              color: Colors.orange.shade700,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '$texto $ayuda',
                style: const TextStyle(fontSize: 13),
              ),
            ),
            IconButton(
              onPressed: () => setState(() => _conexion = null),
              tooltip: 'Cerrar',
              icon: const Icon(Icons.close, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}
