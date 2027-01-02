import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../base/base_home_screen.dart';
import '../../models/navigation_item.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../screens.dart';
import '../perfil/perfil_screen.dart';
import '../../utils/navegacion_carrito.dart';
import '../../widgets/widgets.dart';
import '../../services/firebase_messaging_service.dart';
import '../../services/promocion_navegacion.dart';
import '../../providers/promociones_provider.dart';
import '../../services/pedido_service.dart';
import '../../services/product_service.dart';
import 'widgets/banners_carrusel.dart';
import 'widgets/home/home_accesos.dart';
import 'widgets/home/home_cabecera.dart';
import 'widgets/home/home_estilo.dart';
import 'widgets/home/home_pedidos_recientes.dart';
import 'widgets/home/home_productos.dart';

/// Pantalla principal para usuarios con rol CLIENTE
///
/// Muestra:
/// - Saludo, buscador y resumen de pedidos
/// - Accesos rápidos, banners y categorías
/// - Productos para agregar al carrito
/// - Pedidos recientes
class HomeClienteScreen extends BaseHomeScreen {
  const HomeClienteScreen({super.key});

  @override
  State<HomeClienteScreen> createState() => _HomeClienteScreenState();
}

class _HomeClienteScreenState extends BaseHomeScreenState<HomeClienteScreen>
    with WidgetsBindingObserver {
  static const int _tabInicio = 0;
  static const int _tabProductos = 1;
  static const int _tabPedidos = 2;

  DateTime? _ultimoRefrescoBanners;

  // Buscador del catálogo: el inicio lo enfoca o lo limpia al llevar allí
  final _busquedaController = TextEditingController();
  final _busquedaFocus = FocusNode();

  // Datos propios del inicio (null = cargando). No usan ProductProvider ni
  // PedidoProvider.pedidos: esas listas cambian con los filtros de otros tabs.
  List<Producto>? _productos;
  List<Pedido>? _pedidosRecientes;
  bool _errorProductos = false;
  bool _errorPedidos = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FirebaseMessagingService.bannersActualizados.addListener(_refrescarBanners);
    // App abierta desde una notificación de promoción: abrir el producto
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) PromocionNavegacion.abrirPendiente(context);
    });
  }

  @override
  void dispose() {
    FirebaseMessagingService.bannersActualizados.removeListener(
      _refrescarBanners,
    );
    WidgetsBinding.instance.removeObserver(this);
    _busquedaController.dispose();
    _busquedaFocus.dispose();
    super.dispose();
  }

  /// Al volver la app al primer plano, recargar banners y pedidos (máximo 1 vez por minuto)
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final ahora = DateTime.now();
    if (_ultimoRefrescoBanners != null &&
        ahora.difference(_ultimoRefrescoBanners!) <
            const Duration(minutes: 1)) {
      return;
    }
    _refrescarBanners();
    _refrescarPedidos();
  }

  void _refrescarBanners() {
    if (!mounted) return;
    _ultimoRefrescoBanners = DateTime.now();
    context.read<BannerPublicitarioProvider>().refrescar();
    context.read<PromocionesProvider>().cargar();
  }

  @override
  List<NavigationItem> get navigationItems => [
    NavigationItem(
      icon: Icons.home,
      outlinedIcon: Icons.home_outlined,
      label: 'Inicio',
    ),
    NavigationItem(
      icon: Icons.inventory_2,
      outlinedIcon: Icons.inventory_2_outlined,
      label: 'Productos',
    ),
    NavigationItem(
      icon: Icons.receipt_long,
      outlinedIcon: Icons.receipt_long_outlined,
      label: 'Mis Pedidos',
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
    ProductListScreen(
      enTab: true,
      searchController: _busquedaController,
      searchFocusNode: _busquedaFocus,
    ),
    const PedidosHistorialScreen(enTab: true),
    const PerfilScreen(enTab: true),
  ];

  /// El inicio trae su propia cabecera; los demás tabs usan la barra común.
  @override
  PreferredSizeWidget? get appBar => currentIndex == _tabInicio
      ? null
      : CustomGradientAppBar(
          title: switch (currentIndex) {
            _tabProductos => 'Productos',
            _tabPedidos => 'Mis pedidos',
            _ => 'Mi perfil',
          },
          actions: const [NotificationBadgeAction(), CartBadgeAction()],
        );

  @override
  void onNavigationItemTapped(int index) {
    final volvioAlInicio = index == _tabInicio && currentIndex != _tabInicio;
    super.onNavigationItemTapped(index);
    if (volvioAlInicio) _refrescarPedidos();
  }

  @override
  Future<void> loadInitialData() async {
    if (!mounted) return;
    final filtros = context.read<FiltrosProductoProvider>();
    final reportes = context.read<ReporteProductoDanadoProvider>();
    await Future.wait([
      _intentar(context.read<NotificationProvider>().loadStats),
      _intentar(context.read<PedidoProvider>().loadStats),
      _intentar(context.read<ClientProvider>().getClientPerfil),
      _intentar(() => reportes.cargarReportes(refresh: true)),
      _intentar(context.read<BannerPublicitarioProvider>().cargarBanners),
      _intentar(context.read<PromocionesProvider>().cargar),
      // El tab de productos también las pide al arrancar
      if (filtros.categorias.isEmpty && !filtros.isLoading)
        _intentar(filtros.loadFiltros),
      _cargarProductos(),
      _cargarPedidosRecientes(),
    ]);
  }

  /// Una sección que falla no impide cargar las demás.
  Future<void> _intentar(Future<void> Function() carga) async {
    try {
      await carga();
    } catch (e) {
      debugPrint('❌ [HOME] Error cargando datos: $e');
    }
  }

  Future<void> _cargarProductos() async {
    if (_errorProductos) setState(() => _errorProductos = false);
    final respuesta = await ProductService().getProducts(perPage: 8);
    if (!mounted) return;
    setState(() {
      if (respuesta.success && respuesta.data != null) {
        _productos = respuesta.data!.data;
      } else {
        // Si ya había productos en pantalla, se conservan
        _errorProductos = _productos == null;
      }
    });
  }

  Future<void> _cargarPedidosRecientes() async {
    if (_errorPedidos) setState(() => _errorPedidos = false);
    final respuesta = await PedidoService().getPedidosCliente(perPage: 3);
    if (!mounted) return;
    setState(() {
      if (respuesta.success && respuesta.data != null) {
        _pedidosRecientes = respuesta.data!.data;
      } else {
        _errorPedidos = _pedidosRecientes == null;
      }
    });
  }

  Future<void> _refrescarPedidos() async {
    if (!mounted) return;
    final pedidos = context.read<PedidoProvider>();
    await Future.wait([
      _intentar(() => pedidos.loadStats(refresh: true)),
      _cargarPedidosRecientes(),
    ]);
  }

  Future<void> _refrescarTodo() async {
    await Future.wait([
      _refrescarPedidos(),
      _cargarProductos(),
      _intentar(context.read<BannerPublicitarioProvider>().refrescar),
      _intentar(context.read<PromocionesProvider>().cargar),
      _intentar(context.read<FiltrosProductoProvider>().loadFiltros),
    ]);
  }

  void _abrirBuscador() {
    // Desde el inicio se busca en todo el catálogo, no en el último filtro
    if (context.read<FiltrosProductoProvider>().hayFiltrosActivos) {
      _abrirCatalogo();
    } else {
      navigateToIndex(_tabProductos);
    }
    // El campo recién acepta el foco cuando su tab ya es visible
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _busquedaFocus.requestFocus();
    });
  }

  /// Abre el catálogo en una categoría (null = todas), sin filtros anteriores.
  void _abrirCatalogo([int? categoriaId]) {
    final filtros = context.read<FiltrosProductoProvider>();
    _busquedaController.clear();
    filtros.seleccionarMarca(null);
    filtros.seleccionarCategoria(categoriaId);
    context.read<ProductProvider>().loadProducts(categoryId: categoriaId);
    navigateToIndex(_tabProductos);
  }

  Future<void> _abrirPedido(Pedido pedido) async {
    await Navigator.pushNamed(context, '/pedido-detalle', arguments: pedido.id);
    _refrescarPedidos();
  }

  Widget _buildInicio() {
    final pedidos = context.watch<PedidoProvider>();
    final categorias = context.watch<FiltrosProductoProvider>().categorias;
    final nombre = context.watch<AuthProvider>().user?.name.trim() ?? '';

    return RefreshIndicator(
      onRefresh: _refrescarTodo,
      // El indicador sale por debajo de la barra fija
      edgeOffset: MediaQuery.paddingOf(context).top + HomeBarraSuperior.alto,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          HomeBarraSuperior(onBuscar: _abrirBuscador),
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HomeCabecera(
                  nombre: nombre.isEmpty ? 'Cliente' : nombre,
                  stats: pedidos.stats,
                  cargandoStats: pedidos.isLoadingStats,
                  onVerPedidos: () => navigateToIndex(_tabPedidos),
                ),
                HomeAccesosRapidos(
                  accesos: [
                    HomeAcceso(
                      Icons.storefront_outlined,
                      'Catálogo',
                      _abrirCatalogo,
                    ),
                    HomeAcceso(
                      Icons.receipt_long_outlined,
                      'Pedidos',
                      () => navigateToIndex(_tabPedidos),
                    ),
                    HomeAcceso(
                      Icons.shopping_bag_outlined,
                      'Mis compras',
                      () => Navigator.pushNamed(context, '/mis-ventas'),
                    ),
                    HomeAcceso(
                      Icons.shopping_cart_outlined,
                      'Carrito',
                      () => NavegacionCarrito.abrir(context),
                    ),
                  ],
                ),
                _buildBanners(),
                if (categorias.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  HomeTituloSeccion(
                    titulo: 'Categorías',
                    accion: 'Ver todas',
                    onAccion: _abrirCatalogo,
                  ),
                  HomeCategorias(
                    categorias: categorias,
                    onSeleccionar: _abrirCatalogo,
                  ),
                ],
                const SizedBox(height: 12),
                HomeTituloSeccion(
                  titulo: 'Nuestros productos',
                  accion: 'Ver todos',
                  onAccion: _abrirCatalogo,
                ),
                _buildProductos(),
                const SizedBox(height: 12),
                HomeTituloSeccion(
                  titulo: 'Pedidos recientes',
                  accion: 'Ver todos',
                  onAccion: () => navigateToIndex(_tabPedidos),
                ),
                _buildPedidosRecientes(),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBanners() {
    final provider = context.watch<BannerPublicitarioProvider>();
    // Sin banners (o si fallan) la sección no aparece: al cliente no le sirve
    // un error de publicidad
    if (provider.banners.isEmpty && !provider.isLoading) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: provider.banners.isEmpty
          ? Container(
              height: 170,
              margin: const EdgeInsets.symmetric(horizontal: HomeEstilo.margen),
              decoration: BoxDecoration(
                color: HomeEstilo.fondoSuave(context),
                borderRadius: BorderRadius.circular(16),
              ),
            )
          : BannersCarrusel(banners: provider.banners, height: 170),
    );
  }

  Widget _buildProductos() {
    if (_errorProductos) {
      return HomeAviso(
        icono: Icons.cloud_off_outlined,
        mensaje: 'No se pudieron cargar los productos',
        accion: 'Reintentar',
        onAccion: _cargarProductos,
      );
    }
    if (_productos?.isEmpty ?? false) {
      return HomeAviso(
        icono: Icons.inventory_2_outlined,
        mensaje: 'No hay productos disponibles por ahora',
        accion: 'Actualizar',
        onAccion: _cargarProductos,
      );
    }
    return HomeProductos(productos: _productos);
  }

  Widget _buildPedidosRecientes() {
    if (_errorPedidos) {
      return HomeAviso(
        icono: Icons.cloud_off_outlined,
        mensaje: 'No se pudieron cargar tus pedidos',
        accion: 'Reintentar',
        onAccion: _cargarPedidosRecientes,
      );
    }
    if (_pedidosRecientes?.isEmpty ?? false) {
      return HomeAviso(
        icono: Icons.receipt_long_outlined,
        mensaje: 'Todavía no hiciste pedidos',
        accion: 'Ver catálogo',
        onAccion: _abrirCatalogo,
      );
    }
    return HomePedidosRecientes(
      pedidos: _pedidosRecientes,
      onAbrir: _abrirPedido,
    );
  }
}
