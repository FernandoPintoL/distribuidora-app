import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../models/models.dart';
import '../providers/providers.dart';
import '../widgets/notificaciones/notificacion_tile.dart';
import '../widgets/widgets.dart';
import 'cliente/widgets/home/home_estilo.dart';
import 'notificaciones/historial_notificaciones_screen.dart';
import 'notificaciones/notificacion_navegacion.dart';
import 'pedidos/widgets/pedido_piezas.dart';
import 'products/widgets/catalogo_grilla.dart';

/// Bandeja de notificaciones: HOY + no leídas anteriores (igual que la campana
/// de la web), con filtros por categoría y agrupada por día.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  String? _categoria; // null = Todas
  late final NotificationProvider _provider;

  @override
  void initState() {
    super.initState();
    timeago.setLocaleMessages('es', timeago.EsMessages());
    _provider = context.read<NotificationProvider>();
    // Mientras esta pantalla esté abierta, los eventos en tiempo real recargan la lista
    _provider.pantallaAbierta();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _provider.loadBandeja();
    });
  }

  @override
  void dispose() {
    _provider.pantallaCerrada();
    super.dispose();
  }

  void _avisar(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
  }

  Future<void> _abrirHistorial() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const HistorialNotificacionesScreen()),
    );
    // Al volver, reflejar lo marcado/eliminado en el historial
    if (mounted) _provider.loadBandeja();
  }

  Future<void> _eliminar(AppNotification n) async {
    final bien = await _provider.deleteNotification(n.id);
    _avisar(bien ? 'Notificación eliminada' : 'No se pudo eliminar');
  }

  Future<void> _marcarTodas() async {
    final bien = await _provider.markAllAsRead();
    _avisar(bien ? 'Todas marcadas como leídas' : 'No se pudieron marcar');
  }

  Future<void> _eliminarTodas() async {
    final confirmado = await confirmarEliminacion(
      context,
      titulo: '¿Eliminar todas?',
      texto:
          'Se borran todas tus notificaciones, también las del historial. '
          'No se puede deshacer.',
      accion: 'Eliminar todas',
    );
    if (!confirmado) return;
    final bien = await _provider.deleteAllNotifications();
    _avisar(bien ? 'Notificaciones eliminadas' : 'No se pudieron eliminar');
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotificationProvider>();

    return Scaffold(
      appBar: CustomGradientAppBar(
        title: 'Notificaciones',
        actions: [
          if (provider.unreadCount > 0)
            IconButton(
              icon: const Icon(Icons.done_all),
              tooltip: 'Marcar todas como leídas',
              onPressed: _marcarTodas,
            ),
          PopupMenuButton<VoidCallback>(
            tooltip: 'Más opciones',
            onSelected: (accion) => accion(),
            itemBuilder: (context) => [
              PopupMenuItem(
                value: _abrirHistorial,
                child: const Text('Ver historial'),
              ),
              PopupMenuItem(
                value: _eliminarTodas,
                child: Text(
                  'Eliminar todas',
                  style: TextStyle(color: PedidoAviso.rojo(context)),
                ),
              ),
            ],
          ),
        ],
      ),
      body: _buildCuerpo(provider),
    );
  }

  Widget _buildCuerpo(NotificationProvider provider) {
    final acento = HomeEstilo.acento(context);

    if (provider.notifications.isEmpty) {
      if (provider.isLoading) {
        return Center(child: CircularProgressIndicator(color: acento));
      }
      if (provider.error != null) {
        return CatalogoMensaje(
          icono: Icons.cloud_off_outlined,
          titulo: 'No se pudieron cargar las notificaciones',
          detalle: 'Revisa tu internet e intenta de nuevo',
          accion: 'Reintentar',
          onAccion: provider.loadBandeja,
        );
      }
    }

    final visibles = _categoria == null
        ? provider.notifications
        : provider.notifications
              .where((n) => n.categoria == _categoria)
              .toList();

    return Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: NotificacionCategoriaChips(
            seleccionada: _categoria,
            noLeidas: provider.noLeidasPorCategoria,
            onChanged: (c) => setState(() => _categoria = c),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: provider.loadBandeja,
            color: acento,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                if (visibles.isEmpty) ...[
                  const SizedBox(height: 60),
                  CatalogoMensaje(
                    icono: Icons.notifications_none,
                    titulo: _categoria == null
                        ? 'Estás al día'
                        : 'Nada nuevo en esta categoría',
                    detalle: 'Aquí ves las de hoy y las que aún no leíste',
                    accion: 'Ver anteriores',
                    onAccion: _abrirHistorial,
                  ),
                ] else ...[
                  for (final grupo in agruparNotificacionesPorDia(
                    visibles,
                    etiquetaAnteriores: 'Anteriores sin leer',
                  )) ...[
                    NotificacionGrupoHeader(grupo.key),
                    for (final n in grupo.value)
                      NotificacionTile(
                        key: ValueKey(n.id),
                        notificacion: n,
                        onTap: () {
                          if (!n.read) provider.markAsRead(n.id);
                          abrirDestinoNotificacion(context, n);
                        },
                        onToggleLeida: () => n.read
                            ? provider.markAsUnread(n.id)
                            : provider.markAsRead(n.id),
                        onEliminar: () => _eliminar(n),
                      ),
                  ],
                  Center(
                    child: TextButton(
                      onPressed: _abrirHistorial,
                      style: TextButton.styleFrom(foregroundColor: acento),
                      child: const Text('Ver notificaciones anteriores'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
