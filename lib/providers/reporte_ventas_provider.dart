import 'package:flutter/foundation.dart';
import '../models/models.dart';
import '../services/services.dart';

/// Reporte de productos vendidos. La pantalla guarda lo que muestra.
class ReporteVentasProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();

  /// Lo de [preventistaId] o lo de [todos]; sin ninguno decide el servidor,
  /// igual que al abrir el reporte en la web.
  Future<ApiResponse<ReporteVentas>> obtenerReporte({
    required DateTime desde,
    required DateTime hasta,
    int? preventistaId,
    bool todos = false,
  }) async {
    try {
      final respuesta = await _apiService.getReporteProductosVendidos(
        desde: desde,
        hasta: hasta,
        preventistaId: preventistaId,
        todos: todos,
      );
      final datos = respuesta.data as Map<String, dynamic>;
      if (datos['success'] == true) {
        return ApiResponse(
          success: true,
          message: '',
          data: ReporteVentas.fromJson(datos),
        );
      }
      final motivo = datos['message'] ?? datos['error'];
      return ApiResponse(
        success: false,
        message: motivo is String ? motivo : 'Error al generar el reporte',
      );
    } catch (e) {
      debugPrint('Error al cargar el reporte de ventas: $e');
      return ApiResponse(
        success: false,
        message: 'Revisa tu conexión e intenta de nuevo',
      );
    }
  }

  /// El reporte en PDF; null si no se pudo generar.
  Future<List<int>?> descargarPdf({
    required DateTime desde,
    required DateTime hasta,
    int? preventistaId,
    bool todos = false,
  }) async {
    try {
      return await _apiService.descargarReporteProductosVendidosPdf(
        desde: desde,
        hasta: hasta,
        preventistaId: preventistaId,
        todos: todos,
      );
    } catch (e) {
      debugPrint('Error al descargar el PDF del reporte: $e');
      return null;
    }
  }
}
