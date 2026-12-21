double _numero(dynamic valor) => double.tryParse('$valor') ?? 0;

/// Lo vendido entre dos fechas. Las cantidades son unidades físicas: los combos
/// cuentan por sus componentes.
class ReporteVentas {
  final int productosDistintos;
  final double unidades;
  final double unidadesEnCombos;
  final double monto;
  final double precioPromedio;

  /// De más a menos unidades.
  final List<ProductoVendido> productos;
  final List<VentaReportada> ventas;

  /// Las que el chofer no pudo entregar.
  final List<VentaSinEntregar> sinEntregar;
  final double unidadesSinEntregar;
  final double montoSinEntregar;

  /// De quién es este reporte; null = de todos.
  final int? preventistaId;

  /// Para elegir de quién ver las ventas. Vacío = el usuario ve solo lo suyo.
  final List<({int id, String nombre})> preventistas;

  ReporteVentas.fromJson(Map<String, dynamic> json)
    : this._(
        json,
        json['totales'] as Map<String, dynamic>,
        json['rechazos'] as Map<String, dynamic>? ?? const {},
      );

  ReporteVentas._(
    Map<String, dynamic> json,
    Map<String, dynamic> totales,
    Map<String, dynamic> rechazos,
  ) : productosDistintos = totales['cantidad_productos'] ?? 0,
      unidades = _numero(totales['cantidad_total_vendida']),
      unidadesEnCombos = _numero(totales['cantidad_en_combos']),
      monto = _numero(totales['total_venta_general']),
      precioPromedio = _numero(totales['precio_promedio_general']),
      productos = [
        for (final p in json['productos'] as List) ProductoVendido.fromJson(p),
      ]..sort((a, b) => b.unidades.compareTo(a.unidades)),
      ventas = [
        for (final v in json['ventas'] as List) VentaReportada.fromJson(v),
      ],
      sinEntregar = [
        for (final v in rechazos['ventas'] as List? ?? const [])
          VentaSinEntregar.fromJson(v),
      ],
      unidadesSinEntregar = _numero(rechazos['unidades']),
      montoSinEntregar = _numero(rechazos['monto']),
      preventistaId = json['preventista_id'],
      preventistas = [
        for (final p in json['preventistas'] as List? ?? const [])
          (id: p['id'] as int, nombre: p['name'] as String),
      ];
}

class ProductoVendido {
  final int id;
  final String nombre;
  final String? codigo;
  final double unidades;
  final double unidadesEnCombos;
  final double precioPromedio;
  final double monto;

  ProductoVendido.fromJson(Map<String, dynamic> json)
    : id = json['id'],
      nombre = json['nombre'] ?? 'Producto #${json['id']}',
      codigo = json['codigo'],
      unidades = _numero(json['cantidad_total']),
      unidadesEnCombos = _numero(json['cantidad_en_combos']),
      precioPromedio = _numero(json['precio_promedio']),
      monto = _numero(json['total_venta']);
}

class VentaReportada {
  final int id;
  final String numero;
  final String cliente;
  final String? preventista;
  final DateTime fecha;
  final double total;
  final String estadoEntrega;
  final String? colorEntrega;

  VentaReportada.fromJson(Map<String, dynamic> json)
    : id = json['id'],
      numero = json['numero'] ?? '#${json['id']}',
      cliente = json['cliente'] ?? '',
      preventista = json['preventista'],
      fecha = DateTime.parse(json['fecha']).toLocal(),
      total = _numero(json['total']),
      estadoEntrega = json['estado_entrega_nombre'] ?? 'Sin entrega asignada',
      colorEntrega = json['estado_entrega_color'];
}

class VentaSinEntregar {
  final int id;
  final String numero;
  final String cliente;
  final String? preventista;
  final String? chofer;

  /// "Rechazo total", "Cliente cerrado" o "No contactado".
  final String tipo;
  final String? motivo;
  final DateTime? cuando;
  final double total;
  final double unidades;

  VentaSinEntregar.fromJson(Map<String, dynamic> json)
    : id = json['venta_id'],
      numero = json['numero'] ?? '#${json['venta_id']}',
      cliente = json['cliente'] ?? '',
      preventista = json['preventista'],
      chofer = json['chofer'],
      tipo = json['tipo_label'],
      motivo = json['motivo'],
      cuando = DateTime.tryParse('${json['confirmado_en']}')?.toLocal(),
      total = _numero(json['total']),
      unidades = _numero(json['unidades']);
}
