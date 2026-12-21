import 'package:flutter/foundation.dart';

import '../services/api_service.dart';

/// Precios promocionales vigentes (notificaciones y banners con producto).
///
/// Solo sirve para MOSTRAR el precio antes de agregar al carrito: el precio
/// que se cobra lo calcula siempre el servidor (carrito y proforma).
class PromocionesProvider with ChangeNotifier {
  final ApiService _api = ApiService();

  Map<int, double> _precios = {};
  bool _cargando = false;

  /// Precio promocional del producto, o null si no tiene promoción vigente.
  double? precioPara(int productoId) => _precios[productoId];

  bool get hayPromociones => _precios.isNotEmpty;

  Future<void> cargar() async {
    if (_cargando) return;
    _cargando = true;
    try {
      final response = await _api.get('/app/promociones/precios');
      final data = response.data;
      if (data is Map && data['success'] == true && data['data'] is List) {
        final nuevos = <int, double>{};
        for (final item in data['data'] as List) {
          final id = (item['producto_id'] as num?)?.toInt();
          final precio = (item['precio'] as num?)?.toDouble();
          if (id != null && precio != null) nuevos[id] = precio;
        }
        if (!mapEquals(nuevos, _precios)) {
          _precios = nuevos;
          notifyListeners();
        }
      }
    } catch (e) {
      // Sin promociones visibles no pasa nada: el carrito cobra igual el precio correcto
      debugPrint('⚠️ [PROMOCIONES] No se pudieron cargar: $e');
    } finally {
      _cargando = false;
    }
  }
}
