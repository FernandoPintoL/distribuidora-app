import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../services/services.dart';
import '../../widgets/widgets.dart';
import '../../widgets/notificaciones/notificacion_tile.dart';
import 'notificacion_navegacion.dart';

/// Historial completo de notificaciones del usuario (las leídas se conservan
/// 90 días), paginado con scroll infinito y filtrable por categoría.
class HistorialNotificacionesScreen extends StatefulWidget {
  const HistorialNotificacionesScreen({super.key});

  @override
  State<HistorialNotificacionesScreen> createState() => _HistorialNotificacionesScreenState();
}

class _HistorialNotificacionesScreenState extends State<HistorialNotificacionesScreen> {
  final _service = NotificationService();
  final _scroll = ScrollController();

  final List<AppNotification> _items = [];
  String? _categoria;
  bool _soloNoLeidas = false;
  int _pagina = 0;
  bool _hayMas = true;
  bool _cargando = false;
  String? _error;
  int _total = 0;

  /// Evita mezclar respuestas de filtros anteriores
  int _consulta = 0;

  static const _meses = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) _cargarMas();
    });
    _reiniciar();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _reiniciar() {
    _consulta++;
    setState(() {
      _items.clear();
      _pagina = 0;
      _hayMas = true;
      _error = null;
      _cargando = false;
    });
    _cargarMas();
  }

  Future<void> _cargarMas() async {
    if (_cargando || !_hayMas) return;
    final consulta = _consulta;
    setState(() {
      _cargando = true;
      _error = null;
    });

    try {
      final pagina = await _service.getHistorial(
        categoria: _categoria,
        estado: _soloNoLeidas ? 'no_leidas' : 'todas',
        page: _pagina + 1,
      );
      if (!mounted || consulta != _consulta) return;
      setState(() {
        _items.addAll(pagina.items);
        _pagina = pagina.paginaActual;
        _hayMas = pagina.hayMas;
        _total = pagina.total;
      });
    } catch (e) {
      if (!mounted || consulta != _consulta) return;
      setState(() => _error = 'No se pudo cargar el historial');
    } finally {
      if (mounted && consulta == _consulta) setState(() => _cargando = false);
    }
  }

  Future<void> _marcar(AppNotification n, {required bool leida}) async {
    final provider = context.read<NotificationProvider>();
    final ok = leida ? await provider.markAsRead(n.id) : await provider.markAsUnread(n.id);
    if (!ok || !mounted) return;
    setState(() {
      final i = _items.indexWhere((x) => x.id == n.id);
      if (i != -1) _items[i] = _items[i].copyWith(read: leida);
    });
    provider.loadStats();
  }

  Future<void> _eliminar(AppNotification n) async {
    // Quitar al instante (Dismissible) y restaurar si el servidor falla
    final index = _items.indexWhere((x) => x.id == n.id);
    if (index == -1) return;
    setState(() {
      _items.removeAt(index);
      _total = _total > 0 ? _total - 1 : 0;
    });

    final ok = await context.read<NotificationProvider>().deleteNotification(n.id);
    if (ok || !mounted) return;
    setState(() {
      _items.insert(index.clamp(0, _items.length), n);
      _total++;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No se pudo eliminar la notificación')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final grupos = agruparNotificacionesPorDia(
      _items,
      formatoFecha: (d) => '${d.day} ${_meses[d.month - 1]} ${d.year}',
    );

    return Scaffold(
      appBar: CustomGradientAppBar(
        title: 'Historial de notificaciones',
        actions: [
          IconButton(
            tooltip: _soloNoLeidas ? 'Mostrar todas' : 'Solo no leídas',
            icon: Icon(_soloNoLeidas ? Icons.mark_email_unread : Icons.mark_email_unread_outlined),
            onPressed: () {
              _soloNoLeidas = !_soloNoLeidas;
              _reiniciar();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          NotificacionCategoriaChips(
            seleccionada: _categoria,
            onChanged: (c) {
              _categoria = c;
              _reiniciar();
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '$_total ${_total == 1 ? 'notificación' : 'notificaciones'}'
                '${_soloNoLeidas ? ' sin leer' : ''} · las leídas se conservan 90 días',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async => _reiniciar(),
              child: _items.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 120),
                        Center(
                          child: _cargando
                              ? const CircularProgressIndicator()
                              : Text(_error ?? 'No hay notificaciones con este filtro'),
                        ),
                      ],
                    )
                  : ListView(
                      controller: _scroll,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.only(bottom: 24),
                      children: [
                        for (final grupo in grupos) ...[
                          NotificacionGrupoHeader(grupo.key),
                          for (final n in grupo.value)
                            NotificacionTile(
                              notificacion: n,
                              onTap: () {
                                if (!n.read) _marcar(n, leida: true);
                                abrirDestinoNotificacion(context, n);
                              },
                              onToggleLeida: () => _marcar(n, leida: !n.read),
                              onEliminar: () => _eliminar(n),
                            ),
                        ],
                        if (_cargando)
                          const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: CircularProgressIndicator()),
                          ),
                        if (_error != null)
                          Center(
                            child: TextButton(onPressed: _cargarMas, child: const Text('Reintentar')),
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
