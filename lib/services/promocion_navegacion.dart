import 'package:flutter/material.dart';

import '../models/models.dart';
import '../screens/products/producto_detalle_screen.dart';
import 'product_service.dart';

/// Navigator global: permite abrir pantallas desde una notificación push,
/// donde no hay un BuildContext a mano.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

/// Abre el detalle del producto o combo que promociona una notificación o
/// un banner.
class PromocionNavegacion {
  PromocionNavegacion._();

  /// Producto pedido mientras la app arrancaba (notificación tocada con la
  /// app cerrada). El inicio del cliente lo abre cuando ya está listo.
  static int? _productoPendiente;

  /// Lee `producto_id` del `data` de un push. Null si no promociona nada.
  static int? productoIdDe(Map<String, dynamic> data) =>
      int.tryParse('${data['producto_id'] ?? ''}');

  /// Deja el producto para abrirlo cuando el inicio esté listo.
  static void dejarPendiente(int productoId) => _productoPendiente = productoId;

  /// Si quedó un producto pendiente, lo abre (una sola vez).
  static Future<void> abrirPendiente(BuildContext context) async {
    final id = _productoPendiente;
    if (id == null) return;
    _productoPendiente = null;
    await abrirProducto(id, context: context);
  }

  /// Se está buscando uno: otro toque no lo abre dos veces.
  static bool _abriendo = false;

  /// Busca el producto y abre su detalle. Con [context] usa ese Navigator;
  /// sin él, el global (desde una notificación con la app abierta).
  static Future<void> abrirProducto(
    int productoId, {
    BuildContext? context,
  }) async {
    final navigator = context != null
        ? Navigator.of(context)
        : appNavigatorKey.currentState;
    if (navigator == null) {
      // La app todavía no terminó de arrancar
      dejarPendiente(productoId);
      return;
    }
    final messenger = ScaffoldMessenger.maybeOf(navigator.context);

    if (_abriendo) return;
    _abriendo = true;
    final ApiResponse<Producto> respuesta;
    try {
      respuesta = await ProductService().getProduct(productoId);
    } finally {
      _abriendo = false;
    }
    final producto = respuesta.data;
    if (!respuesta.success || producto == null) {
      messenger?.showSnackBar(
        const SnackBar(content: Text('Esta promoción ya no está disponible')),
      );
      return;
    }

    if (!navigator.mounted) return;
    await navigator.push(
      MaterialPageRoute(
        builder: (_) => ProductoDetalleScreen(producto: producto),
      ),
    );
  }
}
