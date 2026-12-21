import 'package:flutter/foundation.dart';
import '../models/models.dart';
import '../services/services.dart';

/// Ventas: la lista y el detalle de una.
class VentasProvider with ChangeNotifier {
  final VentaService _ventaService = VentaService();

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  // ✅ NUEVO: Estado para detalle de venta
  Venta? _ventaDetalle;
  bool _isLoadingDetalle = false;

  // Getters para detalle de venta
  Venta? get ventaDetalle => _ventaDetalle;
  bool get isLoadingDetalle => _isLoadingDetalle;

  /// Cargar detalles de una venta específica
  Future<void> loadVentaDetalle(int ventaId) async {
    _isLoadingDetalle = true;
    _errorMessage = null;
    Future.microtask(() => notifyListeners());

    try {
      final response = await _ventaService.getVenta(ventaId);

      if (response.success && response.data != null) {
        _ventaDetalle = response.data;
        _isLoadingDetalle = false;
        _errorMessage = null;

        debugPrint('✅ Detalle de venta cargado: ${_ventaDetalle?.numero}');
      } else {
        _isLoadingDetalle = false;
        _errorMessage = response.message;
        debugPrint('❌ Error: ${response.message}');
      }
    } catch (e) {
      _isLoadingDetalle = false;
      _errorMessage = 'Error inesperado: ${e.toString()}';
      debugPrint('Error loading venta detail: $e');
    } finally {
      Future.microtask(() => notifyListeners());
    }
  }

  /// Una página de la lista de ventas; la pantalla guarda lo que muestra.
  Future<ApiResponse<PaginaVentas>> obtenerVentas({
    int pagina = 1,
    String? estadoPago,
    String busqueda = '',
    DateTime? desde,
    DateTime? hasta,
    int? preventistaId,
    int? creadorId,
  }) => _ventaService.getVentas(
    pagina: pagina,
    estadoPago: estadoPago,
    busqueda: busqueda,
    desde: desde,
    hasta: hasta,
    preventistaId: preventistaId,
    creadorId: creadorId,
  );

  Future<PersonasParaFiltrar?> personasParaFiltrar() =>
      _ventaService.getPersonasFiltro();
}
