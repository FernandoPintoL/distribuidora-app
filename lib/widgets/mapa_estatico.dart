import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../screens/cliente/widgets/home/home_estilo.dart';

/// Imagen fija de un punto en el mapa (Maps Static API), para mirar dónde
/// queda algo sin abrir el mapa interactivo: pesa unos 30 KB y carga rápido
/// aunque la señal sea mala. Al tocarla se abre el mapa de verdad.
class MapaEstatico extends StatelessWidget {
  final double latitud;
  final double longitud;
  final VoidCallback? onTap;
  final double alto;

  /// Texto sobre la imagen que dice qué pasa al tocarla.
  final String accion;

  const MapaEstatico({
    super.key,
    required this.latitud,
    required this.longitud,
    this.onTap,
    this.alto = 150,
    this.accion = 'Ver en el mapa',
  });

  /// Límite de Static API sin plan premium: 640 px por lado (antes de scale).
  static const int _maximo = 640;

  @override
  Widget build(BuildContext context) {
    final radio = BorderRadius.circular(HomeEstilo.radio);

    return Material(
      color: HomeEstilo.fondoSuave(context),
      borderRadius: radio,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: alto,
          width: double.infinity,
          child: LayoutBuilder(
            builder: (context, limites) {
              // Redondeado a 40 px: el mismo tamaño reutiliza la caché
              final ancho = ((limites.maxWidth / 40).ceil() * 40)
                  .clamp(40, _maximo)
                  .toInt();
              final altura = alto.round().clamp(40, _maximo).toInt();
              return Stack(
                fit: StackFit.expand,
                children: [
                  FutureBuilder<Map<String, String>?>(
                    future: _IdentidadAndroid.encabezados(),
                    builder: (context, identidad) {
                      if (identidad.connectionState != ConnectionState.done) {
                        return _Relleno(icono: Icons.map_outlined);
                      }
                      final url = _url(ancho, altura, context);
                      if (url == null) {
                        return _Relleno(icono: Icons.map_outlined);
                      }
                      return CachedNetworkImage(
                        imageUrl: url,
                        // La clave no forma parte de la caché
                        cacheKey: url.split('&key=').first,
                        httpHeaders: identidad.data,
                        fit: BoxFit.cover,
                        fadeInDuration: const Duration(milliseconds: 200),
                        placeholder: (_, _) =>
                            _Relleno(icono: Icons.map_outlined, cargando: true),
                        errorWidget: (_, _, _) =>
                            _Relleno(icono: Icons.location_on_outlined),
                      );
                    },
                  ),
                  if (onTap != null)
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: _Etiqueta(accion),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  String? _url(int ancho, int altura, BuildContext context) {
    final clave = dotenv.maybeGet('GOOGLE_MAPS_API_KEY');
    if (clave == null || clave.isEmpty) return null;
    final punto = '${latitud.toStringAsFixed(6)},${longitud.toStringAsFixed(6)}';
    final escala = MediaQuery.devicePixelRatioOf(context) > 1.5 ? 2 : 1;
    return 'https://maps.googleapis.com/maps/api/staticmap'
        '?center=$punto&zoom=16&size=${ancho}x$altura&scale=$escala'
        '&markers=color:red%7C$punto'
        '&key=$clave';
  }
}

/// Paquete y huella de la firma: la clave solo acepta pedidos de esta app.
abstract final class _IdentidadAndroid {
  static const _canal = MethodChannel('com.distribuidora.paucara/firma');
  static Future<Map<String, String>?>? _pendiente;

  /// Se pide una sola vez por sesión. Fuera de Android no hace falta.
  static Future<Map<String, String>?> encabezados() =>
      _pendiente ??= _leer();

  static Future<Map<String, String>?> _leer() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final huella = await _canal.invokeMethod<String>('sha1');
      if (huella == null) return null;
      return {
        'X-Android-Package': 'com.distribuidora.paucara.distribuidora',
        'X-Android-Cert': huella,
      };
    } catch (e) {
      debugPrint('⚠️ No se pudo leer la firma de la app: $e');
      return null;
    }
  }
}

class _Relleno extends StatelessWidget {
  final IconData icono;
  final bool cargando;

  const _Relleno({required this.icono, this.cargando = false});

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: HomeEstilo.fondoSuave(context),
    child: Center(
      child: cargando
          ? SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: HomeEstilo.textoSuave(context),
              ),
            )
          : Icon(icono, size: 36, color: HomeEstilo.textoSuave(context)),
    ),
  );
}

class _Etiqueta extends StatelessWidget {
  final String texto;

  const _Etiqueta(this.texto);

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(20),
      boxShadow: const [
        BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 1)),
      ],
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.open_in_full, size: 15, color: HomeEstilo.acento(context)),
          const SizedBox(width: 6),
          Text(
            texto,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: HomeEstilo.acento(context),
            ),
          ),
        ],
      ),
    ),
  );
}
