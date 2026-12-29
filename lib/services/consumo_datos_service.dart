import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../models/consumo_datos.dart';
import 'api_service.dart';

/// Consulta el consumo de internet que Android registra para esta app
class ConsumoDatosService {
  static const _canal = MethodChannel(
    'com.distribuidora.paucara/consumo_datos',
  );
  static const int cantidadDias = 30;

  /// Días que se reenvían al servidor en cada envío
  static const int diasAEnviar = 7;

  /// Tiempo mínimo entre dos envíos al servidor
  static const Duration intervaloEnvio = Duration(hours: 2);

  static const _claveUltimoEnvio = 'consumo_datos_ultimo_envio';

  /// Misma clave que usa el registro de FCM: un id por instalación
  static const _claveDispositivo = 'dispositivo_id';

  static bool _enviando = false;

  static bool get disponible =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<Map<String, dynamic>?> _consultar(int dias) async {
    final ahora = DateTime.now();
    final desde = DateTime(ahora.year, ahora.month, ahora.day - (dias - 1));
    return _canal.invokeMapMethod<String, dynamic>('consultar', {
      'desde': desde.millisecondsSinceEpoch,
    });
  }

  Future<ConsumoDatos> obtener() async {
    final datos = await _consultar(cantidadDias);
    return ConsumoDatos.desdeTramos(
      (datos?['tramos'] as List? ?? const []).cast<Map<dynamic, dynamic>>(),
      ahora: DateTime.now(),
      cantidadDias: cantidadDias,
      movilConfiable: datos?['movilConfiable'] as bool? ?? true,
    );
  }

  /// Envía al servidor los totales de los últimos días para verlos en la web.
  /// Como máximo una vez cada [intervaloEnvio], salvo [forzar]. Cada envío
  /// reemplaza los días en el servidor, así que reintentar no duplica.
  /// Nunca lanza: si falla, se intenta en la próxima apertura.
  Future<void> reportar({bool forzar = false}) async {
    if (!disponible || _enviando) return;
    _enviando = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final ultimo = prefs.getInt(_claveUltimoEnvio);
      final ahora = DateTime.now();
      if (!forzar &&
          ultimo != null &&
          ahora.difference(DateTime.fromMillisecondsSinceEpoch(ultimo)) <
              intervaloEnvio) {
        return;
      }

      var dispositivoId = prefs.getString(_claveDispositivo);
      if (dispositivoId == null) {
        dispositivoId = const Uuid().v4();
        await prefs.setString(_claveDispositivo, dispositivoId);
      }

      final datos = await _consultar(diasAEnviar);
      final consumo = ConsumoDatos.desdeTramos(
        (datos?['tramos'] as List? ?? const []).cast<Map<dynamic, dynamic>>(),
        ahora: ahora,
        cantidadDias: diasAEnviar,
      );

      final response = await ApiService().post(
        '/consumo-datos',
        data: {
          'dispositivo_id': dispositivoId,
          'modelo': datos?['modelo'],
          'app_version': datos?['version'],
          'movil_confiable': datos?['movilConfiable'] as bool? ?? true,
          'dias': [
            for (final d in consumo.dias)
              {
                'fecha': _fecha(d.fecha),
                'movil': d.movil,
                'wifi': d.wifi,
                'bajada': d.bajada,
                'subida': d.subida,
              },
          ],
        },
      );

      if ((response.statusCode ?? 0) < 300) {
        await prefs.setInt(_claveUltimoEnvio, ahora.millisecondsSinceEpoch);
      } else {
        debugPrint('⚠️ Consumo de datos no enviado: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('⚠️ No se pudo enviar el consumo de datos: $e');
    } finally {
      _enviando = false;
    }
  }

  static String _fecha(DateTime f) =>
      '${f.year.toString().padLeft(4, '0')}-'
      '${f.month.toString().padLeft(2, '0')}-'
      '${f.day.toString().padLeft(2, '0')}';
}
