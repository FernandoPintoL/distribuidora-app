import '../../../models/models.dart';

/// Lo que lee el cliente sobre su pedido o compra, sin los nombres internos.
///
/// Para él es un solo recorrido: pide (proforma), se lo aprueban y pasa a ser
/// una compra (venta), y se lo entregan (estado logístico).
/// Los filtros usan la misma regla en el servidor (Proforma::etapas): si cambia
/// una, cambiar la otra.
class EstadoCliente {
  final String texto;

  /// "#RRGGBB", como los que manda el servidor.
  final String color;

  /// Por cuál va: 0 enviado, 1 aprobación, 2 preparación o viaje, 3 entrega.
  final int paso;

  /// Se cortó ahí: rechazado, anulado, no se pudo entregar...
  final bool problema;

  /// No queda nada por hacer.
  final bool terminado;

  /// Qué significa y qué sigue, en palabras del cliente.
  final String? ayuda;

  const EstadoCliente(
    this.texto,
    this.color,
    this.paso, {
    this.problema = false,
    this.terminado = false,
    this.ayuda,
  });

  static const _verde = '#16A34A';
  static const _ambar = '#F59E0B';
  static const _azul = '#3B82F6';
  static const _rojo = '#DC2626';

  static const _anulada = EstadoCliente(
    'Compra anulada',
    _rojo,
    2,
    problema: true,
    ayuda: 'Esta compra quedó sin efecto.',
  );

  /// El número de compra, si el pedido ya lo es.
  static int? compraDe(Pedido pedido) =>
      pedido.venta?.id ?? (pedido.esVenta ? pedido.ventaId : null);

  factory EstadoCliente.dePedido(Pedido pedido) {
    final retiro = pedido.tipoEntrega == 'PICKUP';
    if (compraDe(pedido) != null) {
      final venta = pedido.venta;
      return (venta == null ? null : deVenta(venta, retiro: retiro)) ??
          _porProgramar(retiro);
    }
    return switch (pedido.estadoCodigo) {
      'PENDIENTE' => const EstadoCliente(
        'Esperando aprobación',
        _ambar,
        1,
        ayuda:
            'Todavía es un pedido, no una compra. Te avisaremos cuando lo '
            'aprobemos. Mientras tanto puedes cambiar los productos.',
      ),
      'APROBADA' || 'CONVERTIDA' => const EstadoCliente(
        'Aprobado',
        _verde,
        1,
        ayuda: 'Aceptamos tu pedido. Falta registrarlo como compra.',
      ),
      'RECHAZADA' when pedido.anuladoPorCliente => const EstadoCliente(
        'Pedido anulado',
        _rojo,
        1,
        problema: true,
        ayuda: 'Lo anulaste antes de que se aprobara. No se entregará.',
      ),
      'RECHAZADA' => const EstadoCliente(
        'Pedido rechazado',
        _rojo,
        1,
        problema: true,
        ayuda: 'No pudimos aprobarlo, así que no se entregará.',
      ),
      'VENCIDA' => const EstadoCliente(
        'El pedido venció',
        _rojo,
        1,
        problema: true,
        ayuda:
            'Pasó su fecha límite sin aprobarse. Si aún lo necesitas, haz uno '
            'nuevo.',
      ),
      _ => EstadoCliente(pedido.estadoNombre, pedido.estadoColor, 1),
    };
  }

  /// null = compra directa sin entrega: no hay nada que seguir.
  static EstadoCliente? deVenta(Venta venta, {bool? retiro}) {
    final codigo = venta.estadoLogisticoObj?.codigo;
    if (codigo == 'ANULADA' ||
        const {
          'ANULADO',
          'CANCELADO',
        }.contains(venta.estadoDocumentoObj?.codigo?.toUpperCase())) {
      return _anulada;
    }
    final enTienda = retiro ?? venta.proforma?.tipoEntrega == 'PICKUP';
    final conEntrega =
        retiro != null ||
        venta.proformaId != null ||
        venta.proforma != null ||
        venta.entregaId != null;

    switch (codigo) {
      case 'ENTREGADO':
        return const EstadoCliente('Entregado', _verde, 3, terminado: true);
      case 'RETIRADO':
        return const EstadoCliente('Retirado', _verde, 3, terminado: true);
      case 'DEVOLUCION_PARCIAL':
        return const EstadoCliente(
          'Entregado con devolución',
          _ambar,
          3,
          terminado: true,
          ayuda: 'Recibiste la compra y devolviste una parte.',
        );
      case 'CLIENTE_CERRADO':
        return const EstadoCliente(
          'No te encontramos',
          _rojo,
          3,
          problema: true,
          ayuda:
              'Fuimos a entregarte y no había quien reciba. Comunícate con '
              'nosotros para coordinar.',
        );
      case 'RECHAZADO':
        return const EstadoCliente(
          'Entrega rechazada',
          _rojo,
          3,
          problema: true,
          ayuda:
              'Fuimos a entregarte, pero la compra no fue recibida. Si fue un '
              'error, comunícate con nosotros.',
        );
      case 'EN_TRANSITO':
        return const EstadoCliente(
          'En tránsito',
          _azul,
          2,
          ayuda:
              'Ya salió en el vehículo de reparto. Procura que haya alguien '
              'para recibirla.',
        );
      case 'PREPARACION_CARGA':
        return const EstadoCliente(
          'Preparando tu entrega',
          _ambar,
          2,
          ayuda: 'La estamos cargando en el vehículo para salir a repartir.',
        );
      case 'PENDIENTE_RETIRO':
        return const EstadoCliente(
          'Listo para retirar',
          _azul,
          2,
          ayuda: 'Tus productos están listos. Ya puedes pasar a retirarlos.',
        );
      case 'SIN_ENTREGA' || 'SIN_REPORTE' || null:
        // El estado a veces queda atrás de la visita que registró el chofer
        if (venta.ultimaConfirmacion?.tipoEntrega == 'COMPLETA') {
          return const EstadoCliente('Entregado', _verde, 3, terminado: true);
        }
        // Se cerró el reparto sin que el chofer dijera qué pasó con esta
        if (codigo == 'SIN_REPORTE') {
          return const EstadoCliente(
            'Entrega por confirmar',
            _ambar,
            3,
            ayuda:
                'El reparto terminó, pero falta confirmar si la recibiste. Si '
                'no te llegó, avísanos.',
          );
        }
        return conEntrega ? _porProgramar(enTienda) : null;
      default:
        final otro = venta.estadoLogisticoObj!;
        return EstadoCliente(otro.nombre, otro.color ?? _ambar, 2);
    }
  }

  static EstadoCliente _porProgramar(bool retiro) => EstadoCliente(
    retiro ? 'Preparando tu pedido' : 'Por programar entrega',
    _ambar,
    2,
    ayuda: retiro
        ? 'Ya es tu compra. Estamos alistando los productos para que pases a '
              'retirarlos.'
        : 'Ya es tu compra. Falta asignarla a un vehículo de reparto.',
  );
}
