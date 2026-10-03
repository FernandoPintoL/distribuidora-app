import 'package:flutter/foundation.dart';
import '../services/websocket_service.dart';
import '../services/local_notification_service.dart';

class StockNotification {
  final String titulo;
  final String compraNumero;
  final Map<String, dynamic> proveedor;
  final List<Map<String, dynamic>> productos;
  final int cantidadProductos;
  final int? cantidadTotalItems;
  final String fechaIngreso;
  final bool? showQuantities;

  StockNotification({
    required this.titulo,
    required this.compraNumero,
    required this.proveedor,
    required this.productos,
    required this.cantidadProductos,
    this.cantidadTotalItems,
    required this.fechaIngreso,
    this.showQuantities,
  });

  factory StockNotification.fromMap(Map<String, dynamic> map) {
    return StockNotification(
      titulo: map['titulo'] ?? '📦 Nuevo Stock',
      compraNumero: map['compra_numero']?.toString() ?? 'N/A',
      proveedor: map['proveedor'] ?? {},
      productos: List<Map<String, dynamic>>.from(map['productos'] ?? []),
      cantidadProductos: map['cantidad_productos'] ?? 0,
      cantidadTotalItems: map['cantidad_total_items'],
      fechaIngreso: map['fecha_ingreso']?.toString() ?? '',
      showQuantities: map['show_quantities'],
    );
  }

  bool get isClientNotification => showQuantities == false;
}

/// Provider para gestionar notificaciones de nuevo stock disponible
class StockNotificationProvider with ChangeNotifier {
  final WebSocketService _wsService = WebSocketService();
  final LocalNotificationService _localNotificationService = LocalNotificationService();

  StockNotification? _lastNotification;
  bool _isListening = false;

  StockNotification? get lastNotification => _lastNotification;
  bool get isListening => _isListening;

  /// Iniciar a escuchar eventos de stock disponible
  void startListening() {
    if (_isListening) {
      debugPrint('⚠️ Ya estoy escuchando stock.disponible');
      return;
    }

    debugPrint('🎧 [StockNotificationProvider] Iniciando listener para stock.disponible');
    _isListening = true;

    // Escuchar eventos del WebSocket
    _wsService.stockDisponibleStream.listen(
      (event) async {
        debugPrint('📦 [StockNotificationProvider] Evento recibido: ${event['type']}');
        if (event['type'] == 'disponible' && event['data'] != null) {
          _lastNotification = StockNotification.fromMap(event['data']);

          // Mostrar notificación local
          await _showLocalNotification(_lastNotification!);

          // Notificar listeners
          notifyListeners();
        }
      },
      onError: (error) {
        debugPrint('❌ Error escuchando stock.disponible: $error');
      },
      onDone: () {
        debugPrint('⚠️ Stream de stock.disponible cerrado');
        _isListening = false;
      },
    );
  }

  /// Mostrar notificación local simplificada
  Future<void> _showLocalNotification(StockNotification notification) async {
    try {
      // Notificación simplificada: solo nombre, SKU y cantidad
      final productosSimple = notification.productos
          .map((p) =>
              '${p['producto_nombre'] ?? 'Producto'} (SKU: ${p['sku'] ?? 'N/A'}) - ${p['cantidad_llegada'] ?? 0} unidades')
          .join('\n');

      await _localNotificationService.showStockDisponibleNotification(
        titulo: '📦 Nuevo Stock',
        body: productosSimple,
        compraNumero: notification.compraNumero,
      );

      debugPrint('✅ [StockNotificationProvider] Notificación de stock mostrada (simplificada)');
    } catch (e) {
      debugPrint('❌ Error mostrando notificación local: $e');
    }
  }

  /// Detener la escucha
  void stopListening() {
    debugPrint('🎧 [StockNotificationProvider] Deteniendo listener');
    _isListening = false;
  }

  @override
  void dispose() {
    stopListening();
    super.dispose();
  }
}
