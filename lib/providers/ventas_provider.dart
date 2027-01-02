import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/models.dart';
import '../services/services.dart';

/// Ventas: la lista y el detalle de una.
class VentasProvider with ChangeNotifier {
  final VentaService _ventaService;
  late final StreamSubscription _ventaSubscription;
  late final StreamSubscription _proformaSubscription;
  final _cambios = StreamController<void>.broadcast();
  int _consultaRecarga = 0;

  VentasProvider({
    VentaService? ventaService,
    WebSocketService? webSocketService,
  }) : _ventaService = ventaService ?? VentaService() {
    final socket = webSocketService ?? WebSocketService();
    _ventaSubscription = socket.ventaStream.listen((event) {
      _cambios.add(null);
      _recargarDetalle(event['data']['venta_id']);
    });
    _proformaSubscription = socket.proformaStream.listen((event) {
      if (event['type'] == 'converted') _cambios.add(null);
    });
  }

  /// Avisa que cambió una venta o que un pedido se convirtió en venta.
  Stream<void> get cambios => _cambios.stream;

  /// Si la venta que cambió es la del detalle, la trae de nuevo sin mostrar carga.
  Future<void> _recargarDetalle(dynamic ventaId) async {
    if (ventaId == null || _ventaDetalle?.id != ventaId) return;

    // Un cambio puede avisarse varias veces: vale solo la última respuesta
    final consulta = ++_consultaRecarga;
    final response = await _ventaService.getVenta(ventaId);
    if (consulta != _consultaRecarga || _ventaDetalle?.id != ventaId) return;

    if (response.success && response.data != null) {
      _ventaDetalle = response.data;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _ventaSubscription.cancel();
    _proformaSubscription.cancel();
    _cambios.close();
    super.dispose();
  }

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
    String? etapa,
  }) => _ventaService.getVentas(
    pagina: pagina,
    estadoPago: estadoPago,
    busqueda: busqueda,
    desde: desde,
    hasta: hasta,
    preventistaId: preventistaId,
    creadorId: creadorId,
    etapa: etapa,
  );

  Future<PersonasParaFiltrar?> personasParaFiltrar() =>
      _ventaService.getPersonasFiltro();
}
