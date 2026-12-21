/// Precio de un producto según cuántas unidades se llevan.
class PrecioRango {
  final int minima;

  /// null = sin límite.
  final int? maxima;
  final double precio;

  /// Tipo de precio del rango ("P. Descuento").
  final String nombre;

  const PrecioRango({
    required this.minima,
    required this.maxima,
    required this.precio,
    required this.nombre,
  });

  /// null si al rango le falta el precio o la cantidad.
  static PrecioRango? desdeJson(Map<String, dynamic> json) {
    final minima = num.tryParse('${json['cantidad_minima']}')?.toInt();
    final maxima = num.tryParse('${json['cantidad_maxima']}')?.toInt();
    final precio = double.tryParse('${json['precio_unitario']}');
    if (minima == null || precio == null || precio <= 0) return null;
    final tipo = json['tipo_precio'];
    return PrecioRango(
      minima: minima,
      maxima: maxima,
      precio: precio,
      nombre: tipo is Map ? '${tipo['nombre'] ?? ''}' : '',
    );
  }

  bool incluye(int cantidad) =>
      cantidad >= minima && (maxima == null || cantidad <= maxima!);

  String get texto => maxima == null
      ? '$minima o más'
      : maxima == minima
      ? '$minima'
      : '$minima a $maxima';
}
