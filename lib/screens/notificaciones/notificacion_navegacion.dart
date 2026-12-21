import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../services/promocion_navegacion.dart';
import '../../widgets/notificaciones/notificacion_tile.dart';
import '../cliente/widgets/home/home_estilo.dart';

/// Abre la pantalla relacionada con una notificación. Compartido por la
/// bandeja y el historial.
///
/// Prioridad:
/// 1. Proforma convertida → la venta generada.
/// 2. Notificación de proforma → detalle de la proforma.
/// 3. Tiene venta → detalle de la venta.
/// 4. Tiene entrega y el usuario es chofer → detalle de la entrega
///    (esa pantalla es la del chofer).
/// 5. Promociona un producto → detalle del producto.
/// 6. Sin pantalla asociada (avisos, stock, recurrentes…) → mensaje completo
///    en una hoja inferior.
void abrirDestinoNotificacion(BuildContext context, AppNotification n) {
  final nav = Navigator.of(context);
  final esProforma = n.type.startsWith('proforma.');

  if (n.type == 'proforma.convertida' && n.ventaId != null) {
    nav.pushNamed('/venta-detalle', arguments: n.ventaId);
    return;
  }
  if (esProforma && n.proformaId != null) {
    nav.pushNamed('/pedido-detalle', arguments: n.proformaId);
    return;
  }
  if (n.ventaId != null) {
    nav.pushNamed('/venta-detalle', arguments: n.ventaId);
    return;
  }
  if (n.entregaId != null && _esChofer(context)) {
    nav.pushNamed('/chofer/entrega-detalle', arguments: n.entregaId);
    return;
  }
  if (n.proformaId != null) {
    nav.pushNamed('/pedido-detalle', arguments: n.proformaId);
    return;
  }

  final productoId = n.productoId;
  if (productoId != null) {
    PromocionNavegacion.abrirProducto(productoId, context: context);
    return;
  }

  _mostrarDetalle(context, n);
}

bool _esChofer(BuildContext context) {
  final roles = context.read<AuthProvider>().user?.roles ?? const [];
  return roles.any((r) => r.toLowerCase() == 'chofer');
}

/// Hoja inferior con la imagen, el título y el mensaje completos.
void _mostrarDetalle(BuildContext context, AppNotification n) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).cardColor,
    builder: (context) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(HomeEstilo.radio),
              child: NotificacionImagen(n, alto: 260),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                NotificacionIcono(n),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    n.titulo,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            if (n.message.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                n.message,
                style: const TextStyle(fontSize: 15, height: 1.4),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              timeago.format(n.createdAt, locale: 'es'),
              style: TextStyle(
                fontSize: 13,
                color: HomeEstilo.textoSuave(context),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
