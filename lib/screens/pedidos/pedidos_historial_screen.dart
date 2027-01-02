import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_colors.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../widgets/widgets.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../products/widgets/catalogo_filtros.dart';
import '../products/widgets/catalogo_grilla.dart';
import 'widgets/pedido_card.dart';
import 'widgets/pedidos_filtros.dart';

/// Pedidos del cliente, o los de todos sus clientes para el preventista.
///
/// Los filtros viven en [PedidoProvider]: lo que se ve elegido siempre es lo
/// que se usó para la lista, aunque la pantalla esté abierta dos veces (tab
/// del inicio y '/mis-pedidos').
class PedidosHistorialScreen extends StatefulWidget {
  /// Argumento de la ruta para abrir sin el filtro inicial del día.
  static const String verTodos = 'todos';

  /// Dentro de un tab: la barra superior la pone la pantalla que lo contiene.
  final bool enTab;

  const PedidosHistorialScreen({super.key, this.enTab = false});

  @override
  State<PedidosHistorialScreen> createState() => _PedidosHistorialScreenState();
}

class _PedidosHistorialScreenState extends State<PedidosHistorialScreen>
    with WidgetsBindingObserver {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();

  /// El cliente solo ve los suyos: no hace falta decir de quién es cada uno.
  late final bool _esCliente =
      (context.read<AuthProvider>().user?.roles ?? const []).any(
        (rol) => rol.toLowerCase() == 'cliente',
      );

  PedidoProvider get _pedidos => context.read<PedidoProvider>();

  /// Con lo que arranca la lista: lo que se entrega hoy. Por fecha del pedido
  /// saldría vacía: casi todos se piden para el día siguiente.
  static PedidosFechas get _delDia =>
      PedidosFechas(entrega: PedidosFechas.dias(0, 0));

  /// El [_delDia] con que se abrió, para pasarlo a hoy si cambia la fecha.
  late PedidosFechas _inicial = _delDia;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<EstadosProvider>().loadEstadosYEstadisticas();
      // Para mostrar los nombres de los filtros elegidos
      if (!_esCliente) _pedidos.cargarPersonasFiltro();
      final todos =
          ModalRoute.of(context)?.settings.arguments ==
          PedidosHistorialScreen.verTodos;
      _cargar(
        estado: null,
        busqueda: null,
        fechas: todos ? const PedidosFechas() : _inicial,
        personas: (preventista: null, creador: null),
      );
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final anterior = _inicial;
    _inicial = _delDia;
    // Quedó abierta desde otro día: "hoy" ya es otra fecha
    if (anterior != _inicial && PedidosFechas.de(_pedidos) == anterior) {
      _elegirFechas(_inicial);
    } else {
      _recargar();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onScroll() {
    final posicion = _scrollController.position;
    // Si la página siguiente falló, se reintenta con el botón
    if (posicion.pixels >= posicion.maxScrollExtent * 0.9 &&
        _pedidos.errorMessage == null) {
      _pedidos.loadMorePedidos();
    }
  }

  Future<void> _cargar({
    required String? estado,
    required String? busqueda,
    required PedidosFechas fechas,
    PedidosPersonas? personas,
    bool refresh = false,
  }) {
    if (!refresh && _scrollController.hasClients) _scrollController.jumpTo(0);
    final (:preventista, :creador) = personas ?? _personas;
    return _pedidos.loadPedidos(
      preventistaId: preventista,
      creadorId: creador,
      estado: estado,
      search: busqueda,
      fechaDesde: fechas.creacion?.start,
      fechaHasta: fechas.creacion?.end,
      fechaVencimientoDesde: fechas.vencimiento?.start,
      fechaVencimientoHasta: fechas.vencimiento?.end,
      fechaEntregaSolicitadaDesde: fechas.entrega?.start,
      fechaEntregaSolicitadaHasta: fechas.entrega?.end,
      refresh: refresh,
    );
  }

  PedidosPersonas get _personas => (
    preventista: _pedidos.filtroPreventistaId,
    creador: _pedidos.filtroCreadorId,
  );

  void _elegirPersonas(PedidosPersonas personas) => _cargar(
    estado: _pedidos.filtroEstado,
    busqueda: _pedidos.filtroBusqueda,
    fechas: PedidosFechas.de(_pedidos),
    personas: personas,
  );

  /// Los mismos filtros. Con [refresh] no se tapa la lista ni se ve que carga.
  Future<void> _recargar({bool refresh = true}) async {
    await Future.wait([
      context.read<EstadosProvider>().refreshEstadisticas(),
      _cargar(
        estado: _pedidos.filtroEstado,
        busqueda: _pedidos.filtroBusqueda,
        fechas: PedidosFechas.de(_pedidos),
        refresh: refresh,
      ),
    ]);
  }

  void _elegirEstado(String? estado) {
    final fechas = PedidosFechas.de(_pedidos);
    _cargar(
      estado: estado,
      busqueda: _pedidos.filtroBusqueda,
      // Ninguno de los que se entregan hoy está atrasado
      fechas: estado == EtapaPedido.atrasados && fechas == _inicial
          ? const PedidosFechas()
          : fechas,
    );
  }

  void _buscar() {
    _searchFocusNode.unfocus();
    // Los pedidos se muestran como "#125"
    final texto = _searchController.text.trim().replaceFirst('#', '');
    final fechas = PedidosFechas.de(_pedidos);
    _cargar(
      estado: _pedidos.filtroEstado,
      busqueda: texto.isEmpty ? null : texto,
      // Lo que se busca puede ser de cualquier día
      fechas: texto.isNotEmpty && fechas == _inicial
          ? const PedidosFechas()
          : fechas,
    );
  }

  void _elegirFechas(PedidosFechas fechas) => _cargar(
    estado: _pedidos.filtroEstado,
    busqueda: _pedidos.filtroBusqueda,
    fechas: fechas,
  );

  Future<void> _abrirFechas() async {
    _searchFocusNode.unfocus();
    final fechas = await elegirFechasPedidos(
      context,
      PedidosFechas.de(_pedidos),
    );
    if (fechas != null && mounted) _elegirFechas(fechas);
  }

  void _quitarFiltros() {
    _searchController.clear();
    _cargar(
      estado: null,
      busqueda: null,
      fechas: const PedidosFechas(),
      personas: (preventista: null, creador: null),
    );
  }

  void _abrir(Pedido pedido) {
    final esVenta = pedido.esVenta;
    Navigator.pushNamed(
      context,
      esVenta ? '/venta-detalle' : '/pedido-detalle',
      arguments: esVenta ? pedido.ventaId : pedido.id,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PedidoProvider>();
    final fechas = PedidosFechas.de(provider);
    final conPersonas =
        provider.filtroPreventistaId != null ||
        provider.filtroCreadorId != null;

    return Scaffold(
      appBar: widget.enTab
          ? null
          : const CustomGradientAppBar(title: 'Mis pedidos'),
      body: Column(
        children: [
          CatalogoBuscador(
            controller: _searchController,
            focusNode: _searchFocusNode,
            hint: _esCliente
                ? 'Buscar por número de pedido'
                : 'Buscar pedido o cliente',
            onBuscar: _buscar,
            onLimpiar: () {
              _searchController.clear();
              _buscar();
            },
            accion: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  onPressed: _abrirFechas,
                  tooltip: 'Filtrar por fecha',
                  color: Colors.white,
                  icon: Badge(
                    isLabelVisible: fechas.hay,
                    backgroundColor: AppColors.secondaryLight,
                    child: const Icon(Icons.calendar_month_outlined),
                  ),
                ),
                IconButton(
                  onPressed: provider.isLoading
                      ? null
                      : () => _recargar(refresh: false),
                  tooltip: 'Recargar',
                  color: Colors.white,
                  disabledColor: Colors.white54,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ),
          PedidosEstados(
            elegido: provider.filtroEstado,
            paraCliente: _esCliente,
            conTotales:
                !fechas.hay && !conPersonas && provider.filtroBusqueda == null,
            onElegir: _elegirEstado,
          ),
          if (!_esCliente)
            PedidosPersonasFiltro(
              elegidas: (
                preventista: provider.filtroPreventistaId,
                creador: provider.filtroCreadorId,
              ),
              onCambio: _elegirPersonas,
            ),
          if (_esCliente)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(
                'Aquí está todo lo que pediste. Cuando aprobamos un pedido, '
                'pasa a ser una compra.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: HomeEstilo.textoSuave(context),
                ),
              ),
            ),
          if (fechas.hay)
            Align(
              alignment: Alignment.centerLeft,
              child: PedidosFechasActivas(
                fechas: fechas,
                onCambio: _elegirFechas,
              ),
            ),
          Expanded(child: _buildLista(provider, fechas)),
        ],
      ),
    );
  }

  Widget _buildLista(PedidoProvider provider, PedidosFechas fechas) {
    final acento = HomeEstilo.acento(context);
    final pedidos = provider.pedidos;

    if (pedidos.isEmpty) {
      if (provider.isLoading) {
        return Center(child: CircularProgressIndicator(color: acento));
      }
      if (provider.errorMessage != null) {
        return CatalogoMensaje(
          icono: Icons.cloud_off_outlined,
          titulo: 'No se pudieron cargar los pedidos',
          detalle: provider.errorMessage,
          accion: 'Reintentar',
          onAccion: () => _elegirEstado(provider.filtroEstado),
        );
      }
      final otroFiltro =
          provider.filtroPreventistaId != null ||
          provider.filtroCreadorId != null ||
          provider.filtroEstado != null ||
          provider.filtroBusqueda != null;
      if (!otroFiltro && fechas == _inicial) {
        return CatalogoMensaje(
          icono: Icons.today_outlined,
          titulo: _esCliente
              ? 'No tienes entregas para hoy'
              : 'No hay pedidos para entregar hoy',
          detalle: 'Puedes ver los de otros días',
          accion: 'Ver todos',
          onAccion: _quitarFiltros,
        );
      }
      final filtrado = fechas.hay || otroFiltro;
      return CatalogoMensaje(
        icono: filtrado ? Icons.search_off : Icons.receipt_long_outlined,
        titulo: filtrado ? 'No encontramos pedidos' : 'Aún no hay pedidos',
        detalle: filtrado
            ? 'Prueba con otro filtro o búsqueda'
            : 'Cuando hagas uno, lo verás aquí',
        accion: filtrado ? 'Quitar filtros' : 'Ver productos',
        onAccion: filtrado
            ? _quitarFiltros
            : () => Navigator.pushNamed(context, '/products'),
      );
    }

    return Stack(
      children: [
        // Mientras llega lo nuevo, lo anterior queda atenuado
        IgnorePointer(
          ignoring: provider.isLoading,
          child: Opacity(
            opacity: provider.isLoading ? 0.4 : 1,
            child: RefreshIndicator(
              onRefresh: _recargar,
              color: acento,
              child: ListView.separated(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                itemCount: pedidos.length + 1,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, i) => i == pedidos.length
                    ? _buildPie(provider)
                    : PedidoCard(
                        pedido: pedidos[i],
                        conCliente: !_esCliente,
                        onTap: () => _abrir(pedidos[i]),
                      ),
              ),
            ),
          ),
        ),
        if (provider.isLoading)
          LinearProgressIndicator(
            minHeight: 3,
            color: acento,
            backgroundColor: Colors.transparent,
          ),
      ],
    );
  }

  Widget _buildPie(PedidoProvider provider) {
    final acento = HomeEstilo.acento(context);
    final total = provider.totalItems;
    final Widget contenido;
    if (!provider.hasMorePages) {
      contenido = Text(
        total == 1 ? '1 pedido en total' : '$total pedidos en total',
        style: TextStyle(fontSize: 13, color: HomeEstilo.textoSuave(context)),
      );
    } else if (provider.isLoadingMore) {
      contenido = CircularProgressIndicator(color: acento);
    } else {
      contenido = TextButton(
        onPressed: provider.loadMorePedidos,
        style: TextButton.styleFrom(foregroundColor: acento),
        child: Text(
          provider.errorMessage == null
              ? 'Ver más pedidos'
              : 'No se pudieron cargar más. Reintentar',
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(child: contenido),
    );
  }
}
