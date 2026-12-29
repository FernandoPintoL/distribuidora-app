import '../../../models/devolucion_prestamo_cliente.dart';
import '../../../models/devolucion_prestamo_evento.dart';
import '../../../models/devolucion_prestamo_proveedor.dart';
import '../../../models/prestable.dart';
import '../../../models/prestamo_cliente.dart';
import '../../../models/prestamo_evento.dart';
import '../../../models/prestamo_proveedor.dart';
import '../../../models/prestamo_ubicacion.dart';

/// "2026-08-11T04:00:00Z" a 11/08/2026. El servidor manda el día a medianoche
/// en UTC: la hora no dice nada.
DateTime? fechaPrestamo(String? fecha) {
  final dia = (fecha ?? '').split(RegExp('[T ]')).first;
  return DateTime.tryParse(dia);
}

String fechaCorta(DateTime? fecha) => fecha == null
    ? '—'
    : '${'${fecha.day}'.padLeft(2, '0')}/'
          '${'${fecha.month}'.padLeft(2, '0')}/${fecha.year}';

/// "1 unidad", "70 unidades".
String unidades(int cantidad) =>
    cantidad == 1 ? '1 unidad' : '$cantidad unidades';

/// Un artículo del préstamo y cuánto volvió.
class PrestamoArticulo {
  /// Id del detalle del préstamo.
  final int id;
  final int prestableId;
  final Prestable? prestable;
  final int prestadas;
  int buenas = 0;
  int danadas = 0;

  PrestamoArticulo({
    required this.id,
    required this.prestableId,
    required this.prestable,
    required this.prestadas,
  });

  String get nombre => prestable?.nombre ?? 'Artículo';
  String get tipo => nombreTipo(prestable?.tipo);
  bool get esCanastilla => prestable?.tipo.toUpperCase() == 'CANASTILLA';
  bool get esEmbase => prestable?.tipo.toUpperCase() == 'EMBASES';
  int get faltan => (prestadas - buenas - danadas).clamp(0, prestadas);

  static String nombreTipo(String? tipo) =>
      switch ((tipo ?? '').toUpperCase()) {
        'CANASTILLA' => 'Canastilla',
        'EMBASES' || 'EMBASE' => 'Embase',
        '' => 'Artículo',
        _ => tipo!,
      };
}

/// Una devolución, con lo que volvió de cada artículo.
class PrestamoDevolucion {
  final int id;
  final String? fecha;
  final double garantia;
  final double cobrado;
  final String observaciones;
  final bool anulada;

  /// Por id del detalle: en buen estado y dañadas.
  final Map<int, (int, int)> cantidades;

  PrestamoDevolucion._({
    required this.id,
    required this.fecha,
    required String? garantia,
    required String? cobrado,
    required String? observaciones,
    required String? estado,
    required Iterable<(int?, int, int?)> detalles,
  }) : garantia = double.tryParse(garantia ?? '') ?? 0,
       cobrado = double.tryParse(cobrado ?? '') ?? 0,
       observaciones = (observaciones ?? '').trim(),
       anulada = estado == 'ANULADA',
       cantidades = _sumar(detalles);

  static Map<int, (int, int)> _sumar(Iterable<(int?, int, int?)> detalles) {
    final suma = <int, (int, int)>{};
    for (final (id, buenas, danadas) in detalles) {
      if (id == null) continue;
      final (b, d) = suma[id] ?? (0, 0);
      suma[id] = (b + buenas, d + (danadas ?? 0));
    }
    return suma;
  }

  factory PrestamoDevolucion.cliente(DevolucionCliente d) =>
      PrestamoDevolucion._(
        id: d.id,
        fecha: d.fechaDevolucion,
        garantia: d.montoGarantiaDevueltaTotal,
        cobrado: d.montoCobradoDanioTotal,
        observaciones: d.observaciones,
        estado: d.estado,
        detalles: (d.detalles ?? []).map(
          (e) => (
            e.detallePrestamoCliente?.id,
            e.cantidadDevuelta,
            e.cantidadDaniadaTotal,
          ),
        ),
      );

  factory PrestamoDevolucion.evento(DevolucionEvento d) => PrestamoDevolucion._(
    id: d.id,
    fecha: d.fechaDevolucion,
    garantia: d.montoGarantiaDevueltaTotal,
    cobrado: d.montoCobradoDanioTotal,
    observaciones: d.observaciones,
    estado: d.estado,
    detalles: (d.detalles ?? []).map(
      (e) => (
        e.prestamoEventoDetalleId,
        e.cantidadDevuelta,
        e.cantidadDaniadaTotal,
      ),
    ),
  );

  factory PrestamoDevolucion.proveedor(DevolucionProveedor d) =>
      PrestamoDevolucion._(
        id: d.id,
        fecha: d.fechaDevolucion,
        garantia: d.montoGarantiaDevueltaTotal,
        cobrado: d.montoCobradoDanioTotal,
        observaciones: d.observaciones,
        estado: d.estado,
        detalles: (d.detalles ?? []).map(
          (e) => (
            e.prestamoProveedorDetalleId,
            e.cantidadDevuelta,
            e.cantidadDaniadaTotal,
          ),
        ),
      );
}

/// Los tres tipos de préstamo (cliente, evento y proveedor) vistos igual.
class PrestamoVista {
  /// 'cliente', 'evento' o 'proveedor'.
  final String tipo;
  final int id;
  final String nombre;
  final String? foto;
  final String estado;
  final DateTime? prestadoEl;
  final DateTime? devolverEl;
  final double garantia;

  /// Número que ya tenía el préstamo antes del sistema; vacío si no tiene.
  final String referencia;
  final String? almacen;
  final String? chofer;
  final String? vehiculo;
  final String observaciones;

  /// Sin repetir.
  final List<String> telefonos;
  final List<PrestamoUbicacion> ubicaciones;
  final List<PrestamoArticulo> articulos;
  final List<PrestamoDevolucion> devoluciones;

  /// Lo propio de cada tipo: razón social, encargado...
  final List<(String, String)> datos;

  PrestamoVista._({
    required this.tipo,
    required this.id,
    required this.nombre,
    this.foto,
    required String? estado,
    required String? prestadoEl,
    required String? devolverEl,
    required double? garantia,
    required String? referencia,
    required this.almacen,
    required this.chofer,
    required this.vehiculo,
    String? observaciones,
    required List<String?> telefonos,
    required List<PrestamoUbicacion>? ubicaciones,
    required this.articulos,
    required this.devoluciones,
    List<(String, String?)> datos = const [],
  }) : estado = estado ?? '',
       prestadoEl = fechaPrestamo(prestadoEl),
       devolverEl = fechaPrestamo(devolverEl),
       garantia = garantia ?? 0,
       referencia = (referencia ?? '').trim(),
       observaciones = (observaciones ?? '').trim(),
       telefonos = {
         for (final t in telefonos)
           if ((t ?? '').trim().isNotEmpty) t!.trim(),
       }.toList(),
       ubicaciones = ubicaciones ?? const [],
       datos = [
         for (final (nombre, valor) in datos)
           if ((valor ?? '').trim().isNotEmpty) (nombre, valor!.trim()),
       ] {
    for (final devolucion in devoluciones) {
      if (devolucion.anulada) continue;
      for (final articulo in articulos) {
        final (buenas, danadas) = devolucion.cantidades[articulo.id] ?? (0, 0);
        articulo.buenas += buenas;
        articulo.danadas += danadas;
      }
    }
  }

  factory PrestamoVista(dynamic prestamo, String tipo) => switch (prestamo) {
    PrestamoCliente p => PrestamoVista._(
      tipo: tipo,
      id: p.id,
      nombre: p.cliente?.nombre ?? 'Cliente desconocido',
      foto: p.cliente?.fotoPerfil,
      estado: p.estado,
      prestadoEl: p.fechaPrestamo,
      devolverEl: p.fechaEsperadaDevolucion,
      referencia: p.referencia,
      garantia: p.montoGarantia,
      almacen: p.almacen?.nombre,
      chofer: p.chofer?.name,
      vehiculo: p.vehiculo == null
          ? null
          : '${p.vehiculo!.placa} ${p.vehiculo!.modelo}'.trim(),
      observaciones: p.observaciones,
      telefonos: [p.cliente?.telefono, p.telefonoCliente1, p.telefonoCliente2],
      ubicaciones: p.ubicaciones,
      articulos: [
        for (final d in p.detalles ?? const <PrestamoClienteDetalle>[])
          PrestamoArticulo(
            id: d.id,
            prestableId: d.prestableId,
            prestable: d.prestable,
            prestadas: d.cantidadPrestada,
          ),
      ],
      devoluciones: [
        for (final d in p.devoluciones ?? const <DevolucionCliente>[])
          PrestamoDevolucion.cliente(d),
      ],
      datos: [
        ('Razón social', p.cliente?.razonSocial),
        ('NIT', p.cliente?.nit),
        ('Venta', p.ventaId == null ? null : '#${p.ventaId}'),
        ('Registrado por', p.creador?.name),
      ],
    ),
    PrestamoEvento p => PrestamoVista._(
      tipo: tipo,
      id: p.id,
      nombre: p.nombreEvento ?? 'Evento sin nombre',
      estado: p.estado,
      prestadoEl: p.fechaPrestamo,
      devolverEl: p.fechaEsperadaDevolucion,
      referencia: p.referencia,
      garantia: p.montoGarantia,
      almacen: p.almacen?.nombre,
      chofer: p.chofer?.name,
      vehiculo: p.vehiculoAsignado,
      telefonos: [p.telefonoUno, p.telefonoDos],
      ubicaciones: p.ubicaciones,
      articulos: [
        for (final d in p.detalles ?? const <PrestamoEventoDetalle>[])
          PrestamoArticulo(
            id: d.id,
            prestableId: d.prestableId,
            prestable: d.prestable,
            prestadas: d.cantidadPrestada,
          ),
      ],
      devoluciones: [
        for (final d in p.devoluciones ?? const <DevolucionEvento>[])
          PrestamoDevolucion.evento(d),
      ],
      datos: [
        ('Encargado', p.encargadoEvento),
        ('Dirección', p.direccionEvento),
        ('Cliente', p.cliente?.nombre),
      ],
    ),
    PrestamoProveedor p => PrestamoVista._(
      tipo: tipo,
      id: p.id,
      nombre: p.proveedor?.nombre ?? 'Proveedor desconocido',
      estado: p.estado,
      prestadoEl: p.fechaPrestamo,
      devolverEl: p.fechaEsperadaDevolucion,
      referencia: p.referencia,
      garantia: p.montoGarantia,
      almacen: p.almacen?.nombre,
      chofer: p.chofer?.name,
      vehiculo: p.vehiculoAsignado,
      observaciones: p.observaciones,
      telefonos: [p.proveedor?.telefono],
      ubicaciones: p.ubicaciones,
      articulos: [
        for (final d in p.detalles ?? const <PrestamoProveedorDetalle>[])
          PrestamoArticulo(
            id: d.id,
            prestableId: d.prestableId,
            prestable: d.prestable,
            prestadas: d.cantidadPrestada,
          ),
      ],
      devoluciones: [
        for (final d in p.devoluciones ?? const <DevolucionProveedor>[])
          PrestamoDevolucion.proveedor(d),
      ],
      datos: [
        ('Razón social', p.proveedor?.razonSocial),
        ('NIT', p.proveedor?.nit),
      ],
    ),
    _ => throw ArgumentError('Préstamo desconocido: ${prestamo.runtimeType}'),
  };

  String get titulo => switch (tipo) {
    'evento' => 'Préstamo a evento',
    'proveedor' => 'Préstamo de proveedor',
    _ => 'Préstamo a cliente',
  };

  bool get terminado => estado == 'COMPLETAMENTE_DEVUELTO';

  /// Los de proveedor quedan ANULADO; los demás, CANCELADO.
  bool get cancelado => estado == 'CANCELADO' || estado == 'ANULADO';
  bool get activo => !terminado && !cancelado;

  bool get vencido {
    final limite = devolverEl;
    if (!activo || limite == null) return false;
    final hoy = DateTime.now();
    return limite.isBefore(DateTime(hoy.year, hoy.month, hoy.day));
  }

  /// Nombre y color del estado.
  (String, String) get etiqueta => switch (estado) {
    'PARCIALMENTE_DEVUELTO' => ('Devuelto en parte', '#D97706'),
    'COMPLETAMENTE_DEVUELTO' => ('Terminado', '#16A34A'),
    'CANCELADO' || 'ANULADO' => ('Cancelado', '#DC2626'),
    'VENCIDO' => ('Vencido', '#DC2626'),
    'ACTIVO' => ('Activo', '#503CBD'),
    _ => (estado.isEmpty ? 'Sin estado' : estado, '#64748B'),
  };
}
