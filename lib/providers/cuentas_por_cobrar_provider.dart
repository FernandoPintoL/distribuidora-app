import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../models/models.dart';
import '../services/services.dart';

/// Lo que deben los clientes. Las pantallas guardan lo que muestran.
class CuentasPorCobrarProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();

  /// Una página de cuentas. [estado] es PENDIENTE (todo lo que se debe),
  /// PARCIAL o PAGADO; las fechas son las del vencimiento.
  Future<ApiResponse<PaginaCuentas>> obtenerCuentas({
    int pagina = 1,
    String? estado,
    bool soloVencidas = false,
    String busqueda = '',
    DateTime? desde,
    DateTime? hasta,
    bool masAntiguasPrimero = true,
  }) => _pedir('/cuentas-por-cobrar', PaginaCuentas.fromJson, {
    'page': pagina,
    'per_page': 20,
    'sort_by': 'fecha_vencimiento',
    'sort_order': masAntiguasPrimero ? 'asc' : 'desc',
    'estado': ?estado,
    if (soloVencidas) 'solo_vencidas': 'true',
    if (busqueda.isNotEmpty) 'q': busqueda,
    'fecha_desde': ?desde?.toIso8601String().split('T').first,
    'fecha_hasta': ?hasta?.toIso8601String().split('T').first,
  });

  /// Una cuenta con sus pagos.
  Future<ApiResponse<CuentaPorCobrar>> obtenerCuenta(int id) => _pedir(
    '/cuentas-por-cobrar/$id',
    (json) => CuentaPorCobrar.fromJson(json['data']),
  );

  Future<ApiResponse<T>> _pedir<T>(
    String ruta,
    T Function(Map<String, dynamic>) leer, [
    Map<String, dynamic>? filtros,
  ]) async {
    try {
      final Response respuesta = await _apiService.get(
        ruta,
        queryParameters: filtros,
      );
      final datos = respuesta.data as Map<String, dynamic>;
      if (datos['success'] == true) {
        return ApiResponse(success: true, message: '', data: leer(datos));
      }
      return ApiResponse(
        success: false,
        message: switch (respuesta.statusCode) {
          403 => 'No tienes permiso para ver las cuentas por cobrar',
          404 => 'Esta cuenta ya no existe',
          _ => 'Intenta de nuevo en un momento',
        },
      );
    } catch (e) {
      debugPrint('Error en $ruta: $e');
      return ApiResponse(
        success: false,
        message: 'Revisa tu conexión e intenta de nuevo',
      );
    }
  }
}
