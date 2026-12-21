import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../../config/app_urls.dart';
import '../../models/models.dart';
import '../../screens/cliente/widgets/home/filtro_chip.dart';
import '../../screens/cliente/widgets/home/home_estilo.dart';
import '../../screens/pedidos/widgets/pedido_piezas.dart';
import '../../services/local_notification_service.dart';

/// Tarjeta de una notificación (bandeja e historial), con su imagen si el
/// servidor mandó una.
///
/// Deslizar a la izquierda la elimina (con confirmación); el menú ⋮ permite
/// marcar como leída / no leída o eliminar.
class NotificacionTile extends StatelessWidget {
  final AppNotification notificacion;
  final VoidCallback onTap;
  final VoidCallback onToggleLeida;
  final VoidCallback onEliminar;

  const NotificacionTile({
    super.key,
    required this.notificacion,
    required this.onTap,
    required this.onToggleLeida,
    required this.onEliminar,
  });

  Future<bool> _confirmarEliminar(BuildContext context) => confirmarEliminacion(
    context,
    titulo: '¿Eliminar esta notificación?',
    texto: notificacion.titulo,
    accion: 'Eliminar',
  );

  @override
  Widget build(BuildContext context) {
    final n = notificacion;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Dismissible(
        key: ValueKey(n.id),
        direction: DismissDirection.endToStart,
        background: Container(
          decoration: BoxDecoration(
            color: const Color(0xFFDC2626),
            borderRadius: BorderRadius.circular(HomeEstilo.radio),
          ),
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          child: const Icon(Icons.delete_outline, color: Colors.white),
        ),
        confirmDismiss: (_) => _confirmarEliminar(context),
        onDismissed: (_) => onEliminar(),
        child: _buildTarjeta(context),
      ),
    );
  }

  Widget _buildTarjeta(BuildContext context) {
    final n = notificacion;
    final acento = HomeEstilo.acento(context);
    final fondo = Theme.of(context).cardColor;

    return Material(
      color: n.read
          ? fondo
          : Color.alphaBlend(Colors.blue.withValues(alpha: 0.09), fondo),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(HomeEstilo.radio),
        side: BorderSide(
          color: n.read
              ? HomeEstilo.borde(context)
              : acento.withValues(alpha: 0.35),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NotificacionImagen(n, alto: 170),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NotificacionIcono(n),
                  const SizedBox(width: 12),
                  Expanded(child: _buildTexto(context, acento)),
                  _buildMenu(context),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTexto(BuildContext context, Color acento) {
    final n = notificacion;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          n.titulo,
          style: TextStyle(
            fontSize: 15,
            fontWeight: n.read ? FontWeight.w500 : FontWeight.w700,
          ),
        ),
        if (n.message.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            n.message,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, height: 1.35),
          ),
        ],
        const SizedBox(height: 6),
        Row(
          children: [
            if (!n.read) ...[
              Semantics(
                label: 'Sin leer',
                child: CircleAvatar(radius: 4, backgroundColor: acento),
              ),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                timeago.format(n.createdAt, locale: 'es'),
                style: TextStyle(
                  fontSize: 13,
                  color: HomeEstilo.textoSuave(context),
                ),
              ),
            ),
          ],
        ),
        if (n.productoId != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                'Ver producto',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: acento,
                ),
              ),
              Icon(Icons.chevron_right, size: 20, color: acento),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildMenu(BuildContext context) {
    return PopupMenuButton<VoidCallback>(
      tooltip: 'Opciones',
      icon: Icon(
        Icons.more_vert,
        size: 20,
        color: HomeEstilo.textoSuave(context),
      ),
      onSelected: (accion) => accion(),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: onToggleLeida,
          child: Text(
            notificacion.read ? 'Marcar como no leída' : 'Marcar como leída',
          ),
        ),
        PopupMenuItem(
          value: () async {
            if (await _confirmarEliminar(context)) onEliminar();
          },
          child: Text(
            'Eliminar',
            style: TextStyle(color: PedidoAviso.rojo(context)),
          ),
        ),
      ],
    );
  }
}

/// Imagen que mandó el servidor. Sin imagen, o si no carga, no ocupa lugar.
class NotificacionImagen extends StatelessWidget {
  final AppNotification notificacion;
  final double alto;

  const NotificacionImagen(this.notificacion, {super.key, required this.alto});

  @override
  Widget build(BuildContext context) {
    final url = LocalNotificationService.resolverUrlImagen(
      notificacion.imagenUrl,
      baseWeb: AppUrls.baseUrlWeb,
    );
    if (url == null) return const SizedBox.shrink();

    return CachedNetworkImage(
      imageUrl: url,
      memCacheHeight: 720,
      imageBuilder: (_, imagen) => Container(
        height: alto,
        // Las fotos de productos vienen sobre blanco y no se deben recortar
        color: Colors.white,
        child: Image(
          image: imagen,
          fit: BoxFit.contain,
          excludeFromSemantics: true,
        ),
      ),
      placeholder: (_, _) =>
          Container(height: alto, color: HomeEstilo.fondoSuave(context)),
      errorWidget: (_, _, _) => const SizedBox.shrink(),
    );
  }
}

class NotificacionIcono extends StatelessWidget {
  final AppNotification notificacion;

  const NotificacionIcono(this.notificacion, {super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: notificacion.color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Icon(notificacion.icon, size: 22, color: notificacion.color),
  );
}

/// Pregunta antes de eliminar una o todas.
Future<bool> confirmarEliminacion(
  BuildContext context, {
  required String titulo,
  required String texto,
  required String accion,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: Text(titulo),
        content: Text(texto),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogo, false),
            style: TextButton.styleFrom(
              foregroundColor: HomeEstilo.acento(dialogo),
            ),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogo, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            child: Text(accion),
          ),
        ],
      ),
    ) ??
    false;

/// Encabezado de grupo ("Hoy", "Ayer", "Anteriores", fechas…).
class NotificacionGrupoHeader extends StatelessWidget {
  final String titulo;
  const NotificacionGrupoHeader(this.titulo, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: Text(
        titulo,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Fila de filtros por categoría con contador de no leídas.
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
    'proformas': 'Pedidos',
    'entregas': 'Entregas',
    'creditos': 'Créditos',
    'avisos': 'Avisos',
  };

  @override
  Widget build(BuildContext context) {
    final total = noLeidas.values.fold<int>(0, (a, b) => a + b);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
      child: Row(
        children: [
          for (final MapEntry(key: codigo, value: nombre) in categorias.entries)
            FiltroChip(
              nombre: nombre,
              activo: seleccionada == codigo,
              onTap: () => onChanged(codigo),
              cantidad: switch (codigo == null ? total : noLeidas[codigo]) {
                null || 0 => null,
                > 99 => '99+',
                final sinLeer => '$sinLeer',
              },
            ),
        ],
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
  final ayer = DateTime(ahora.year, ahora.month, ahora.day - 1);
  final grupos = <String, List<AppNotification>>{};

  for (final n in items) {
    final dia = DateTime(n.createdAt.year, n.createdAt.month, n.createdAt.day);
    final clave = dia == hoy
        ? 'Hoy'
        : dia == ayer
        ? 'Ayer'
        : etiquetaAnteriores ??
              (formatoFecha?.call(dia) ??
                  '${dia.day}/${dia.month}/${dia.year}');
    grupos.putIfAbsent(clave, () => []).add(n);
  }
  return grupos.entries.toList();
}
