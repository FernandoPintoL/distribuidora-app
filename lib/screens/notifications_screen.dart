import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../providers/providers.dart';
import '../models/models.dart';
import '../widgets/widgets.dart';
import '../widgets/notificaciones/notificacion_tile.dart';
import '../config/config.dart';
import 'notificaciones/historial_notificaciones_screen.dart';
import 'notificaciones/notificacion_navegacion.dart';

/// Bandeja de notificaciones: HOY + no leídas anteriores (igual que la campana
/// de la web), con pestañas por categoría y agrupada por día.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _isFirstLoad = true;
  String? _categoria; // null = Todas
  late final NotificationProvider _provider;

  @override
  void initState() {
    super.initState();
    timeago.setLocaleMessages('es', timeago.EsMessages());
    _provider = context.read<NotificationProvider>();
    // Mientras esta pantalla esté abierta, los eventos en tiempo real recargan la lista
    _provider.pantallaAbierta();
  }

  @override
  void dispose() {
    _provider.pantallaCerrada();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isFirstLoad) {
      _isFirstLoad = false;
      WidgetsBinding.instance.addPostFrameCallback((_) => _provider.loadBandeja());
    }
  }

  void _abrirHistorial() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const HistorialNotificacionesScreen()),
    ).then((_) {
      // Al volver, reflejar lo marcado/eliminado en el historial
      if (mounted) _provider.loadBandeja();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomGradientAppBar(
        title: 'Notificaciones',
        actions: [
          Consumer<NotificationProvider>(
            builder: (context, provider, child) {
              if (provider.unreadCount == 0) return const SizedBox.shrink();
              return IconButton(
                icon: const Icon(Icons.done_all),
                tooltip: 'Marcar todas como leídas',
                onPressed: () => _markAllAsRead(context),
              );
            },
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'historial') _abrirHistorial();
              if (value == 'delete_all') _confirmDeleteAll(context);
            },
            itemBuilder: (context) {
              final rojo = Theme.of(context).brightness == Brightness.dark
                  ? Colors.red.shade400
                  : Colors.red;
              return [
                const PopupMenuItem(
                  value: 'historial',
                  child: Row(
                    children: [
                      Icon(Icons.history),
                      SizedBox(width: 8),
                      Text('Ver historial'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'delete_all',
                  child: Row(
                    children: [
                      Icon(Icons.delete_sweep, color: rojo),
                      const SizedBox(width: 8),
                      Text('Eliminar todas', style: TextStyle(color: rojo)),
                    ],
                  ),
                ),
              ];
            },
          ),
        ],
      ),
      body: Consumer<NotificationProvider>(
        builder: (context, provider, child) {
          if (provider.isLoading && provider.notifications.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          if (provider.error != null && provider.notifications.isEmpty) {
            return _buildError(context, provider);
          }

          final visibles = _categoria == null
              ? provider.notifications
              : provider.notifications.where((n) => n.categoria == _categoria).toList();
          final grupos = agruparNotificacionesPorDia(visibles, etiquetaAnteriores: 'Anteriores sin leer');

          return Column(
            children: [
              NotificacionCategoriaChips(
                seleccionada: _categoria,
                noLeidas: provider.noLeidasPorCategoria,
                onChanged: (c) => setState(() => _categoria = c),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: provider.loadBandeja,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 24),
                    children: [
                      if (visibles.isEmpty) _buildVacio(context),
                      for (final grupo in grupos) ...[
                        NotificacionGrupoHeader(grupo.key),
                        for (final n in grupo.value)
                          NotificacionTile(
                            notificacion: n,
                            onTap: () {
                              if (!n.read) provider.markAsRead(n.id);
                              abrirDestinoNotificacion(context, n);
                            },
                            onToggleLeida: () =>
                                n.read ? provider.markAsUnread(n.id) : provider.markAsRead(n.id),
                            onEliminar: () => _eliminar(context, provider, n),
                          ),
                      ],
                      const SizedBox(height: 8),
                      Center(
                        child: TextButton.icon(
                          onPressed: _abrirHistorial,
                          icon: const Icon(Icons.history),
                          label: const Text('Ver notificaciones anteriores'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildVacio(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(top: 80, bottom: 16, left: 24, right: 24),
      child: Column(
        children: [
          Icon(
            Icons.notifications_none,
            size: 88,
            color: isDarkMode ? Colors.grey[600] : Colors.grey[300],
          ),
          const SizedBox(height: 16),
          Text(
            _categoria == null ? 'Estás al día' : 'Nada en esta categoría hoy',
            style: TextStyle(
              fontSize: AppTextStyles.headlineSmall(context).fontSize!,
              color: isDarkMode ? Colors.grey[300] : Colors.grey[700],
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Aquí ves las notificaciones de hoy y las que aún no leíste.',
            style: TextStyle(
              fontSize: AppTextStyles.bodyMedium(context).fontSize!,
              color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildError(BuildContext context, NotificationProvider provider) {
    final rojo = Theme.of(context).brightness == Brightness.dark ? Colors.red.shade400 : Colors.red;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: rojo),
            const SizedBox(height: 16),
            Text(
              provider.error!,
              style: TextStyle(color: rojo, fontSize: AppTextStyles.bodyLarge(context).fontSize!),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: provider.loadBandeja,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _eliminar(BuildContext context, NotificationProvider provider, AppNotification n) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await provider.deleteNotification(n.id);
    messenger.showSnackBar(
      SnackBar(
        content: Text(ok ? 'Notificación eliminada' : 'No se pudo eliminar la notificación'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _markAllAsRead(BuildContext context) async {
    final provider = context.read<NotificationProvider>();
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final messenger = ScaffoldMessenger.of(context);
    final success = await provider.markAllAsRead();

    if (mounted) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            success ? 'Todas las notificaciones marcadas como leídas' : 'Error al marcar notificaciones',
          ),
          backgroundColor: success
              ? (isDarkMode ? Colors.green.shade800 : Colors.green)
              : (isDarkMode ? Colors.red.shade800 : Colors.red),
        ),
      );
    }
  }

  Future<void> _confirmDeleteAll(BuildContext context) async {
    final provider = context.read<NotificationProvider>();
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final messenger = ScaffoldMessenger.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar todas las notificaciones'),
        content: const Text(
          '¿Seguro que quieres eliminar TODAS tus notificaciones? Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: isDarkMode ? Colors.red.shade400 : Colors.red,
            ),
            child: const Text('Eliminar todas'),
          ),
        ],
      ),
    );

    if (mounted && confirmed == true) {
      final success = await provider.deleteAllNotifications();
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(success ? 'Todas las notificaciones eliminadas' : 'Error al eliminar notificaciones'),
            backgroundColor: success
                ? (isDarkMode ? Colors.green.shade800 : Colors.green)
                : (isDarkMode ? Colors.red.shade800 : Colors.red),
          ),
        );
      }
    }
  }
}
