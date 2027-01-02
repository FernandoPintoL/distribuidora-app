import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../models/navigation_item.dart';
import '../../providers/providers.dart';
import '../../widgets/widgets.dart';
import '../base/base_home_screen.dart';
import '../cliente/widgets/home/home_cabecera.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../perfil/perfil_screen.dart';
import 'entregas_asignadas/widgets/entrega_card.dart';
import 'entregas_asignadas_screen.dart';
import 'prestamos_asignados_screen.dart';
import 'widgets/prestamo_piezas.dart';

/// Pantalla principal del chofer: lo que tiene en curso, todas sus entregas,
/// los préstamos y su perfil.
class HomeChoferScreen extends BaseHomeScreen {
  const HomeChoferScreen({super.key});

  @override
  State<HomeChoferScreen> createState() => _HomeChoferScreenState();
}

class _HomeChoferScreenState extends BaseHomeScreenState<HomeChoferScreen>
    with WidgetsBindingObserver {
  static const int _tabInicio = 0;
  static const int _tabEntregas = 1;
  static const int _tabPrestamos = 2;

  /// Las del último mes; las demás están en la pestaña Entregas.
  static const _dias = 30;
  static const _maximo = 5;

  final _entregasKey = GlobalKey<EntregasAsignadasScreenState>();
  final _busquedaFocus = FocusNode();

  /// Las últimas en curso. null = cargando.
  List<Entrega>? _entregas;
  bool _errorEntregas = false;
  bool _cargandoStats = true;
  bool _refrescando = false;
  DateTime? _ultimoRefresco;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _busquedaFocus.dispose();
    super.dispose();
  }

  /// Al volver la app al primer plano (máximo 1 vez por minuto).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final ultimo = _ultimoRefresco;
    if (ultimo != null &&
        DateTime.now().difference(ultimo) < const Duration(minutes: 1)) {
      return;
    }
    _refrescar();
  }

  @override
  List<NavigationItem> get navigationItems => [
    NavigationItem(
      icon: Icons.home,
      outlinedIcon: Icons.home_outlined,
      label: 'Inicio',
    ),
    NavigationItem(
      icon: Icons.local_shipping,
      outlinedIcon: Icons.local_shipping_outlined,
      label: 'Entregas',
    ),
    NavigationItem(
      icon: Icons.inventory,
      outlinedIcon: Icons.inventory_outlined,
      label: 'Préstamos',
    ),
    NavigationItem(
      icon: Icons.person,
      outlinedIcon: Icons.person_outlined,
      label: 'Perfil',
    ),
  ];

  @override
  List<Widget> get screens => [
    _buildInicio(),
    EntregasAsignadasScreen(key: _entregasKey, busquedaFocus: _busquedaFocus),
    const PrestamosAsignadosScreen(),
    const PerfilScreen(enTab: true),
  ];

  /// El inicio trae su propia cabecera; los demás tabs usan la barra común.
  @override
  PreferredSizeWidget? get appBar => currentIndex == _tabInicio
      ? null
      : CustomGradientAppBar(
          title: switch (currentIndex) {
            _tabEntregas => 'Entregas',
            _tabPrestamos => 'Préstamos',
            _ => 'Mi perfil',
          },
          actions: const [NotificationBadgeAction()],
        );

  @override
  void onNavigationItemTapped(int index) {
    final volvioAlInicio = index == _tabInicio && currentIndex != _tabInicio;
    super.onNavigationItemTapped(index);
    if (volvioAlInicio) _refrescar();
  }

  /// Las entregas y los préstamos completos los cargan sus pestañas.
  @override
  Future<void> loadInitialData() => _refrescar();

  Future<void> _refrescar({bool prestamos = false}) async {
    if (_refrescando || !mounted) return;
    _refrescando = true;
    _ultimoRefresco = DateTime.now();
    try {
      await Future.wait([
        _cargarStats(),
        _cargarEntregas(),
        context.read<NotificationProvider>().loadStats(),
        if (prestamos)
          context.read<PrestamosProvider>().cargarPrestamosDelChofer(0),
      ]);
    } finally {
      _refrescando = false;
    }
  }

  Future<void> _cargarStats() async {
    await context.read<EntregaProvider>().obtenerEstadisticas();
    if (mounted) setState(() => _cargandoStats = false);
  }

  Future<void> _cargarEntregas() async {
    if (_errorEntregas) setState(() => _errorEntregas = false);
    final respuesta = await context.read<EntregaProvider>().obtenerEntregas(
      FiltroEntregas(
        estado: FiltroEntregas.enCurso,
        desde: DateUtils.addDaysToDate(DateTime.now(), -_dias),
        porPagina: _maximo,
      ),
    );
    if (!mounted) return;
    setState(() {
      if (respuesta.success && respuesta.data != null) {
        _entregas = respuesta.data!.entregas;
      } else {
        // Si ya había entregas en pantalla, se conservan
        _errorEntregas = _entregas == null;
      }
    });
  }

  void _buscar() {
    navigateToIndex(_tabEntregas);
    // El campo recién acepta el foco cuando su tab ya es visible
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _busquedaFocus.requestFocus();
    });
  }

  void _verEntregas() {
    _entregasKey.currentState?.verEnCurso();
    navigateToIndex(_tabEntregas);
  }

  Future<void> _abrir(Entrega entrega) async {
    await Navigator.pushNamed(
      context,
      '/chofer/entrega-detalle',
      arguments: entrega.id,
    );
    // Allí pudo cambiar de estado
    if (!mounted) return;
    _entregasKey.currentState?.recargar();
    _refrescar();
  }

  Widget _buildInicio() {
    final nombre = context.watch<AuthProvider>().user?.name.trim() ?? '';
    final stats = context.watch<EntregaProvider>().estadisticas;
    final antiguas = stats?.antiguas ?? 0;

    return RefreshIndicator(
      onRefresh: () => _refrescar(prestamos: true),
      color: HomeEstilo.acento(context),
      // El indicador sale por debajo de la barra fija
      edgeOffset: MediaQuery.paddingOf(context).top + HomeBarraSuperior.alto,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          HomeBarraSuperior(
            onBuscar: _buscar,
            textoBuscar: 'Buscar cliente o entrega...',
            conCarrito: false,
          ),
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HomeCabecera(
                  nombre: nombre.isEmpty ? 'Chofer' : nombre,
                  subtitulo: 'Tus entregas en curso',
                  stats: null,
                  cargandoStats: _cargandoStats,
                  datos: [
                    (stats?.porCargar, 'Por cargar'),
                    (stats?.listas, 'Listas'),
                    (stats?.enCamino, 'En camino'),
                  ],
                  aviso: antiguas == 0
                      ? null
                      : antiguas == 1
                      ? '1 entrega de hace más de un mes sin cerrar'
                      : '$antiguas entregas de hace más de un mes sin cerrar',
                  onVerPedidos: _verEntregas,
                ),
                HomeTituloSeccion(
                  titulo: 'Entregas en curso',
                  accion: 'Ver todas',
                  onAccion: _verEntregas,
                ),
                _buildEntregas(),
                const SizedBox(height: 12),
                HomeTituloSeccion(
                  titulo: 'Préstamos',
                  accion: 'Ver todos',
                  onAccion: () => navigateToIndex(_tabPrestamos),
                ),
                _buildPrestamos(),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEntregas() {
    if (_errorEntregas) {
      return HomeAviso(
        icono: Icons.cloud_off_outlined,
        mensaje: 'No se pudieron cargar las entregas',
        accion: 'Reintentar',
        onAccion: _refrescar,
      );
    }
    final entregas = _entregas;
    if (entregas == null) {
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Center(
          child: CircularProgressIndicator(color: HomeEstilo.acento(context)),
        ),
      );
    }
    if (entregas.isEmpty) {
      return HomeAviso(
        icono: Icons.local_shipping_outlined,
        mensaje: 'No tienes entregas en curso',
        accion: 'Actualizar',
        onAccion: _refrescar,
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: HomeEstilo.margen),
      child: Column(
        children: [
          for (final (i, entrega) in entregas.indexed) ...[
            if (i > 0) const SizedBox(height: 10),
            EntregaCard(
              entrega,
              key: ValueKey(entrega.id),
              onTap: () => _abrir(entrega),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPrestamos() {
    final prestamos = context.watch<PrestamosProvider>();
    if (prestamos.totalPrestamos == 0 && prestamos.errorCarga != null) {
      return HomeAviso(
        icono: Icons.cloud_off_outlined,
        mensaje: 'No se pudieron cargar los préstamos',
        accion: 'Reintentar',
        onAccion: () => prestamos.cargarPrestamosDelChofer(0),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: HomeEstilo.margen),
      child: Material(
        color: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HomeEstilo.radio),
          side: BorderSide(color: HomeEstilo.borde(context)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => navigateToIndex(_tabPrestamos),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: PrestamoCuenta([
              ('Clientes', prestamos.prestamosClientes.length, null),
              ('Eventos', prestamos.prestamosEventos.length, null),
              ('Proveedores', prestamos.prestamosProveedores.length, null),
            ]),
          ),
        ),
      ),
    );
  }
}
