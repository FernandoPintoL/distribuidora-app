import 'package:flutter/material.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../../config/config.dart';
import '../../models/models.dart';

/// Tarjeta de una notificación (bandeja e historial).
///
/// Deslizar a la izquierda la elimina (con confirmación); el menú ⋮ permite
/// marcar como leída / no leída o eliminar.
class NotificacionTile extends StatelessWidget {
  final AppNotification notificacion;
  final VoidCallback onTap;
  final VoidCallback onToggleLeida;

  /// null = no se puede eliminar desde aquí.
  final VoidCallback? onEliminar;

  const NotificacionTile({
    super.key,
    required this.notificacion,
    required this.onTap,
    required this.onToggleLeida,
    this.onEliminar,
  });

  Future<bool> _confirmarEliminar(BuildContext context) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Eliminar notificación'),
            content: const Text('¿Seguro que quieres eliminar esta notificación?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancelar'),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                style: TextButton.styleFrom(
                  foregroundColor: isDark ? Colors.red.shade400 : Colors.red,
                ),
                child: const Text('Eliminar'),
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final theme = Theme.of(context);
    final n = notificacion;
    final rojo = isDark ? Colors.red.shade400 : Colors.red;

    final card = Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      elevation: n.read ? 0 : 2,
      color: n.read
          ? null
          : isDark
              ? Colors.blue.shade900.withAlpha(77)
              : Colors.blue.shade50,
      child: ListTile(
        leading: CircleAvatar(
          // Antes: (isDark ? 0.25 : 0.15 * 255) → en tema oscuro daba alfa 0
          backgroundColor: n.color.withAlpha(((isDark ? 0.25 : 0.15) * 255).round()),
          child: Icon(n.icon, color: n.color, size: 24),
        ),
        title: Text(
          n.title,
          style: TextStyle(
            fontWeight: n.read ? FontWeight.normal : FontWeight.bold,
            fontSize: AppTextStyles.bodyLarge(context).fontSize!,
            color: theme.textTheme.bodyLarge?.color,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (n.message.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                n.message,
                style: TextStyle(
                  fontSize: AppTextStyles.bodyMedium(context).fontSize!,
                  color: isDark ? Colors.grey[400] : Colors.grey[700],
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: 6),
            Text(
              timeago.format(n.createdAt, locale: 'es'),
              style: TextStyle(
                fontSize: AppTextStyles.bodySmall(context).fontSize!,
                color: isDark ? Colors.grey[500] : Colors.grey[600],
              ),
            ),
          ],
        ),
        trailing: PopupMenuButton<String>(
          padding: EdgeInsets.zero,
          icon: Icon(Icons.more_vert, size: 20, color: isDark ? Colors.grey[300] : null),
          onSelected: (value) async {
            if (value == 'toggle_read') {
              onToggleLeida();
            } else if (value == 'delete' && onEliminar != null) {
              if (await _confirmarEliminar(context)) onEliminar!();
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'toggle_read',
              child: Row(
                children: [
                  Icon(n.read ? Icons.mark_email_unread : Icons.mark_email_read, size: 20),
                  const SizedBox(width: 8),
                  Text(n.read ? 'Marcar como no leída' : 'Marcar como leída'),
                ],
              ),
            ),
            if (onEliminar != null)
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete, size: 20, color: rojo),
                    const SizedBox(width: 8),
                    Text('Eliminar', style: TextStyle(color: rojo)),
                  ],
                ),
              ),
          ],
        ),
        onTap: onTap,
      ),
    );

    if (onEliminar == null) return card;

    return Dismissible(
      key: Key('notification-${n.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Colors.red.shade600,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete, color: Colors.white, size: 32),
      ),
      confirmDismiss: (_) => _confirmarEliminar(context),
      onDismissed: (_) => onEliminar!(),
      child: card,
    );
  }
}

/// Encabezado de grupo ("Hoy", "Ayer", "Anteriores", fechas…).
class NotificacionGrupoHeader extends StatelessWidget {
  final String titulo;
  const NotificacionGrupoHeader(this.titulo, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        titulo.toUpperCase(),
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
      ),
    );
  }
}

/// Fila de pestañas por categoría con contador de no leídas.
class NotificacionCategoriaChips extends StatelessWidget {
  /// null = Todas
  final String? seleccionada;
  final ValueChanged<String?> onChanged;
  final Map<String, int> noLeidas;

  const NotificacionCategoriaChips({
    super.key,
    required this.seleccionada,
    required this.onChanged,
    this.noLeidas = const {},
  });

  static const categorias = <String?, String>{
    null: 'Todas',
    'proformas': 'Proformas',
    'entregas': 'Entregas',
    'creditos': 'Créditos',
    'avisos': 'Avisos',
  };

  @override
  Widget build(BuildContext context) {
    final total = noLeidas.values.fold<int>(0, (a, b) => a + b);

    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        children: categorias.entries.map((e) {
          final count = e.key == null ? total : (noLeidas[e.key] ?? 0);
          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(
              label: Text(count > 0 ? '${e.value} · ${count > 99 ? '99+' : count}' : e.value),
              selected: seleccionada == e.key,
              onSelected: (_) => onChanged(e.key),
              visualDensity: VisualDensity.compact,
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Agrupa por día: "Hoy", "Ayer" y, para el resto, [etiquetaAnteriores]
/// (o la fecha si es null).
List<MapEntry<String, List<AppNotification>>> agruparNotificacionesPorDia(
  List<AppNotification> items, {
  String? etiquetaAnteriores,
  String Function(DateTime)? formatoFecha,
}) {
  final ahora = DateTime.now();
  final hoy = DateTime(ahora.year, ahora.month, ahora.day);
  final ayer = hoy.subtract(const Duration(days: 1));
  final grupos = <String, List<AppNotification>>{};

  for (final n in items) {
    final dia = DateTime(n.createdAt.year, n.createdAt.month, n.createdAt.day);
    final clave = dia == hoy
        ? 'Hoy'
        : dia == ayer
            ? 'Ayer'
            : etiquetaAnteriores ?? (formatoFecha?.call(dia) ?? '${dia.day}/${dia.month}/${dia.year}');
    grupos.putIfAbsent(clave, () => []).add(n);
  }
  return grupos.entries.toList();
}
