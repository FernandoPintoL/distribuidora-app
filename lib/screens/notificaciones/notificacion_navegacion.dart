import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../../models/models.dart';
import '../../providers/providers.dart';

/// Abre la pantalla relacionada con una notificación. Compartido por la
/// bandeja y el historial.
///
/// Prioridad:
/// 1. Proforma convertida → la venta generada.
/// 2. Notificación de proforma → detalle de la proforma.
/// 3. Tiene venta → detalle de la venta.
/// 4. Tiene entrega y el usuario es chofer → detalle de la entrega
///    (esa pantalla es la del chofer).
/// 5. Sin pantalla asociada (avisos, stock, recurrentes…) → mensaje completo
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

  _mostrarDetalle(context, n);
}

bool _esChofer(BuildContext context) {
  final roles = context.read<AuthProvider>().user?.roles ?? const [];
  return roles.any((r) => r.toLowerCase() == 'chofer');
}

/// Hoja inferior con el título y el mensaje completos.
void _mostrarDetalle(BuildContext context, AppNotification n) {
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: n.color.withAlpha(38),
                    child: Icon(n.icon, color: n.color),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(n.title, style: theme.textTheme.titleMedium)),
                ],
              ),
              if (n.message.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(n.message, style: theme.textTheme.bodyLarge),
              ],
              const SizedBox(height: 12),
              Text(
                timeago.format(n.createdAt, locale: 'es'),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      );
    },
  );
}
