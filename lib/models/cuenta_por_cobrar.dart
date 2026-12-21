import 'cliente.dart';
import 'pago.dart';

/// Una página de cuentas y cuántas hay de cada estado.
class PaginaCuentas {
  final List<CuentaPorCobrar> cuentas;
  final bool hayMas;
  final ResumenCuentas resumen;

  PaginaCuentas.fromJson(Map<String, dynamic> json)
    : cuentas = [
        for (final cuenta in json['data'] as List)
          CuentaPorCobrar.fromJson(cuenta),
      ],
      hayMas = json['pagination']?['has_more_pages'] == true,
      resumen = ResumenCuentas.fromJson(json['estadisticas']);
}

/// Los totales de lo buscado, sin importar el estado que se esté mirando.
class ResumenCuentas {
  final int total;
  final int porCobrar;
  final int conPagos;
  final int pagadas;
  final int vencidas;
  final int clientes;
  final double monto;
  final double montoVencido;

  ResumenCuentas.fromJson(Map<String, dynamic> json)
    : total = json['total'] ?? 0,
      porCobrar = json['pendientes'] ?? 0,
      conPagos = json['parciales'] ?? 0,
      pagadas = json['pagadas'] ?? 0,
      vencidas = json['cuentas_vencidas'] ?? 0,
      clientes = json['clientes_con_deuda'] ?? 0,
      monto = CuentaPorCobrar._parseDouble(json['monto_total_pendiente']),
      montoVencido = CuentaPorCobrar._parseDouble(json['monto_total_vencido']);
}

class CuentaPorCobrar {
  final int id;
  final int? ventaId;
  final int clienteId;
  final double montoOriginal;
  final double montoPagado;
  final double saldoPendiente;
  final DateTime? fechaVencimiento;
  final int? diasVencido;
  final String estado; // PENDIENTE, PARCIAL, PAGADO
  final String? referenciaDocumento;
  final String? observaciones;
  final Cliente? cliente;
  final CuentaVenta? venta;
  final int pagosCount;
  final DateTime? createdAt;

  /// Solo vienen al pedir una cuenta.
  final List<Pago> pagos;

  CuentaPorCobrar({
    required this.id,
    this.ventaId,
    required this.clienteId,
    required this.montoOriginal,
    required this.montoPagado,
    required this.saldoPendiente,
    this.fechaVencimiento,
    this.diasVencido,
    required this.estado,
    this.referenciaDocumento,
    this.observaciones,
    this.cliente,
    this.venta,
    this.pagosCount = 0,
    this.createdAt,
    this.pagos = const [],
  });

  factory CuentaPorCobrar.fromJson(Map<String, dynamic> json) {
    // Parsear cliente
    Cliente? clienteObj;
    if (json['cliente'] is Map<String, dynamic>) {
      clienteObj = Cliente.fromJson(json['cliente'] as Map<String, dynamic>);
    }

    // Parsear venta relacionada
    CuentaVenta? ventaObj;
    if (json['venta'] is Map<String, dynamic>) {
      ventaObj = CuentaVenta.fromJson(json['venta'] as Map<String, dynamic>);
    }

    return CuentaPorCobrar(
      id: json['id'] as int,
      ventaId: json['venta_id'] as int?,
      clienteId: json['cliente_id'] as int,
      montoOriginal: _parseDouble(json['monto_original']),
      montoPagado: _parseDouble(json['monto_pagado']),
      saldoPendiente: _parseDouble(json['saldo_pendiente']),
      fechaVencimiento: json['fecha_vencimiento'] != null
          ? DateTime.tryParse(json['fecha_vencimiento'] as String)
          : null,
      diasVencido: (json['dias_vencido'] as num?)?.toInt(),
      estado: json['estado'] as String? ?? 'PENDIENTE',
      referenciaDocumento: json['referencia_documento'] as String?,
      observaciones: json['observaciones'] as String?,
      cliente: clienteObj,
      venta: ventaObj,
      pagosCount: json['pagos_count'] as int? ?? 0,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      pagos: [
        for (final pago in json['pagos'] as List? ?? const [])
          Pago.fromJson(pago),
      ],
    );
  }

  static double _parseDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) {
      try {
        return double.parse(value);
      } catch (e) {
        return 0.0;
      }
    }
    if (value is num) return value.toDouble();
    return 0.0;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'venta_id': ventaId,
      'cliente_id': clienteId,
      'monto_original': montoOriginal,
      'monto_pagado': montoPagado,
      'saldo_pendiente': saldoPendiente,
      'fecha_vencimiento': fechaVencimiento?.toIso8601String(),
      'dias_vencido': diasVencido,
      'estado': estado,
      'referencia_documento': referenciaDocumento,
      'observaciones': observaciones,
      'cliente': cliente?.toJson(),
      'venta': venta?.toJson(),
      'pagos_count': pagosCount,
      'created_at': createdAt?.toIso8601String(),
    };
  }

  bool get anulada => estado.toUpperCase() == 'ANULADO';
  bool get debe => saldoPendiente > 0 && !anulada;
  bool get vencida => debe && (diasVencido ?? 0) > 0;

  /// Qué parte ya se pagó, de 0 a 1.
  double get avance =>
      montoOriginal == 0 ? 0 : (montoPagado / montoOriginal).clamp(0.0, 1.0);

  /// La venta, o el folio de las deudas cargadas a mano.
  String get nombre {
    final numero = venta?.numero;
    if (numero != null) return numero;
    return (referenciaDocumento ?? '').isEmpty
        ? 'Cuenta #$id'
        : referenciaDocumento!;
  }

  @override
  String toString() =>
      'CuentaPorCobrar(id: $id, cliente: ${cliente?.nombre}, saldo: $saldoPendiente)';
}

/// Información simplificada de venta relacionada
class CuentaVenta {
  final int id;
  final String? numero;
  final DateTime? fecha;

  CuentaVenta({required this.id, this.numero, this.fecha});

  factory CuentaVenta.fromJson(Map<String, dynamic> json) {
    return CuentaVenta(
      id: json['id'] as int,
      numero: json['numero'] as String?,
      fecha: json['fecha'] != null
          ? DateTime.tryParse(json['fecha'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {'id': id, 'numero': numero, 'fecha': fecha?.toIso8601String()};
  }
}
