import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../services/services.dart';

/// "Guardar cambios" al editar una proforma desde el carrito.
///
/// Actualiza solo los productos y conserva los datos de entrega de la proforma
/// (tipo, dirección, fecha, hora, política de pago y observaciones), sin pasar
/// por la pantalla de Resumen. Antes de guardar muestra qué cambió.
Future<void> guardarCambiosProforma(BuildContext context) async {
  final carrito = context.read<CarritoProvider>();
  final proforma = carrito.proformaEditando;
  if (proforma == null) return;

  if (carrito.isEmpty) {
    _aviso(context, 'El carrito está vacío', Colors.red);
    return;
  }
  if (!carrito.cumpleMinimoUnidades) {
    _aviso(
      context,
      'Debes tener mínimo ${CarritoProvider.minimoUnidades} productos en el carrito '
      '(tienes ${carrito.unidadesParaMinimo})',
      Colors.orange,
    );
    return;
  }

  final cambios = _calcularCambios(proforma, carrito.items);
  final totalNuevo = carrito.total;

  if (cambios.isEmpty) {
    _aviso(context, 'No hay cambios en los productos', Colors.blueGrey);
    return;
  }

  final confirmado = await _confirmarCambios(context, proforma, cambios, totalNuevo);
  if (confirmado != true || !context.mounted) return;

  // Datos de entrega originales
  final fecha = _fechaNoPasada(proforma.fechaEntregaSolicitada ?? proforma.fechaProgramada);
  final tipoEntrega = proforma.tipoEntrega ?? 'DELIVERY';

  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: Center(child: CircularProgressIndicator()),
    ),
  );

  ApiResponse<Pedido> response;
  try {
    response = await ProformaService().actualizarProforma(
      proformaId: proforma.id,
      clienteId: proforma.clienteId ?? carrito.getClienteSeleccionadoId(),
      items: carrito.itemsParaProforma(),
      tipoEntrega: tipoEntrega,
      fechaProgramada: fecha,
      direccionId: proforma.direccionEntregaSolicitadaId ?? proforma.direccionId,
      horaInicio: _hora(proforma.horaEntregaSolicitada),
      horaFin: _hora(proforma.horaEntregaSolicitadaFin) ?? _hora(proforma.horaEntregaSolicitada),
      observaciones: proforma.observaciones,
      politicaPago: proforma.politicaPago ?? 'CONTRA_ENTREGA',
    );
  } catch (e) {
    response = ApiResponse(success: false, message: e.toString());
  }

  if (!context.mounted) return;
  Navigator.of(context, rootNavigator: true).pop(); // cerrar loading

  if (response.success && response.data != null) {
    carrito.limpiarCarrito();
    carrito.limpiarProformaEditando();
    Navigator.pushNamedAndRemoveUntil(
      context,
      '/pedido-creado',
      (route) => route.isFirst,
      arguments: {'pedido': response.data, 'esActualizacion': true},
    );
    return;
  }

  _mostrarError(context, response);
}

/// ¿El carrito difiere de los productos de la proforma que se está editando?
bool hayCambiosSinGuardar(CarritoProvider carrito) {
  final proforma = carrito.proformaEditando;
  if (proforma == null) return false;
  return _calcularCambios(proforma, carrito.items).isNotEmpty;
}

/// Salir del carrito en modo edición: si hay cambios pide confirmación para
/// descartarlos. Al salir limpia el carrito y el modo edición, para que el
/// siguiente pedido nuevo no actualice esta proforma por error.
Future<void> salirDeEdicion(BuildContext context) async {
  final carrito = context.read<CarritoProvider>();
  final proforma = carrito.proformaEditando;

  if (proforma != null && hayCambiosSinGuardar(carrito)) {
    final descartar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Descartar los cambios?'),
        content: Text(
          'Tienes cambios sin guardar en ${proforma.numero}. '
          'Si sales, la proforma queda como estaba.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Seguir editando'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Descartar', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (descartar != true || !context.mounted) return;
  }

  carrito.limpiarCarrito();
  carrito.limpiarProformaEditando();
  if (context.mounted) Navigator.of(context).pop();
}

// ─── Cambios ──────────────────────────────────────────────────────────

class _Cambio {
  final String nombre;
  final int antes;
  final int despues;
  const _Cambio(this.nombre, this.antes, this.despues);

  bool get agregado => antes == 0;
  bool get quitado => despues == 0;
}

List<_Cambio> _calcularCambios(Pedido proforma, List<CarritoItem> items) {
  final antes = <int, int>{};
  final nombres = <int, String>{};
  for (final d in proforma.detalles) {
    antes[d.productoId] = (antes[d.productoId] ?? 0) + d.cantidad;
    nombres[d.productoId] = d.producto?.nombre ?? 'Producto #${d.productoId}';
  }

  final despues = <int, int>{};
  for (final i in items) {
    despues[i.producto.id] = (despues[i.producto.id] ?? 0) + i.cantidad;
    nombres[i.producto.id] = i.producto.nombre;
  }

  final ids = {...antes.keys, ...despues.keys};
  return ids
      .map((id) => _Cambio(nombres[id]!, antes[id] ?? 0, despues[id] ?? 0))
      .where((c) => c.antes != c.despues)
      .toList()
    ..sort((a, b) => a.nombre.compareTo(b.nombre));
}

Future<bool?> _confirmarCambios(
  BuildContext context,
  Pedido proforma,
  List<_Cambio> cambios,
  double totalNuevo,
) {
  final theme = Theme.of(context);

  Widget fila(_Cambio c) {
    final (IconData icono, Color color, String texto) = c.agregado
        ? (Icons.add_circle_outline, Colors.green, 'nuevo · ${c.despues}')
        : c.quitado
            ? (Icons.remove_circle_outline, Colors.red, 'se quita')
            : (Icons.swap_vert, Colors.orange, '${c.antes} → ${c.despues}');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(c.nombre, style: theme.textTheme.bodyMedium)),
          const SizedBox(width: 8),
          Text(texto, style: theme.textTheme.bodyMedium?.copyWith(color: color, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('Guardar cambios en ${proforma.numero}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ...cambios.map(fila),
            const Divider(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Total'),
                Text(
                  'Bs ${proforma.total.toStringAsFixed(2)} → Bs ${totalNuevo.toStringAsFixed(2)}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'La fecha, hora, dirección y forma de pago se mantienen.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Seguir editando'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Guardar'),
        ),
      ],
    ),
  );
}

// ─── Utilidades ───────────────────────────────────────────────────────

/// La fecha solicitada; si ya pasó, hoy (no se puede programar en el pasado).
DateTime _fechaNoPasada(DateTime? fecha) {
  final ahora = DateTime.now();
  final hoy = DateTime(ahora.year, ahora.month, ahora.day);
  if (fecha == null) return hoy;
  final local = fecha.toLocal();
  final dia = DateTime(local.year, local.month, local.day);
  return dia.isBefore(hoy) ? hoy : dia;
}

TimeOfDay? _hora(String? valor) {
  if (valor == null || valor.isEmpty) return null;
  final partes = valor.split(':');
  final h = int.tryParse(partes[0]);
  if (h == null || h < 0 || h > 23) return null;
  return TimeOfDay(hour: h, minute: partes.length > 1 ? int.tryParse(partes[1]) ?? 0 : 0);
}

void _aviso(BuildContext context, String mensaje, Color color) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(mensaje), backgroundColor: color),
  );
}

void _mostrarError(BuildContext context, ApiResponse<Pedido> response) {
  final sinStock = (response.additionalData is Map &&
          (response.additionalData as Map)['productos_sin_stock'] is List)
      ? List<Map<String, dynamic>>.from((response.additionalData as Map)['productos_sin_stock'])
      : const <Map<String, dynamic>>[];

  if (sinStock.isEmpty) {
    _aviso(
      context,
      response.message.isNotEmpty ? response.message : 'No se pudo actualizar la proforma',
      Colors.red,
    );
    return;
  }

  showDialog(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Stock insuficiente'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Ajusta estas cantidades y vuelve a guardar:'),
          const SizedBox(height: 8),
          ...sinStock.map((p) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  '• ${p['producto'] ?? 'Producto'}: pediste ${p['requerido'] ?? '?'}, '
                  'disponible ${p['disponible'] ?? 0}',
                ),
              )),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Entendido'),
        ),
      ],
    ),
  );
}
