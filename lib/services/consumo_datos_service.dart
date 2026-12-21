import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/consumo_datos.dart';

/// Consulta el consumo de internet que Android registra para esta app
class ConsumoDatosService {
  static const _canal = MethodChannel(
    'com.distribuidora.paucara/consumo_datos',
  );
  static const int cantidadDias = 30;

  static bool get disponible =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<ConsumoDatos> obtener() async {
    final ahora = DateTime.now();
    final desde = DateTime(
      ahora.year,
      ahora.month,
      ahora.day - (cantidadDias - 1),
    );
    final datos = await _canal.invokeMapMethod<String, dynamic>('consultar', {
      'desde': desde.millisecondsSinceEpoch,
    });
    return ConsumoDatos.desdeTramos(
      (datos?['tramos'] as List? ?? const []).cast<Map<dynamic, dynamic>>(),
      ahora: ahora,
      cantidadDias: cantidadDias,
      movilConfiable: datos?['movilConfiable'] as bool? ?? true,
    );
  }
}
