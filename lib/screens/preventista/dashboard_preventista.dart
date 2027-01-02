import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../chofer/entregas_asignadas_screen.dart';
import '../chofer/mis_visitas_historial_screen.dart';
import '../chofer/prestamos_asignados_screen.dart';
import '../cliente/widgets/home/home_accesos.dart';
import '../cliente/widgets/home/home_cabecera.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../perfil/widgets/perfil_opciones.dart';
import '../products/product_list_screen.dart';
import 'dashboard_preventista_widgets.dart';
import 'stock_download_service.dart';

/// Inicio del preventista y del administrador.
///
/// Los números del día, las visitas, las ventas del mes y la cartera son del
/// preventista: a quien no lo es no se le muestran en cero, no aparecen.
class DashboardPreventista extends StatefulWidget {
  final VoidCallback onVerClientes;
  final VoidCallback onVerPedidos;

  const DashboardPreventista({
    super.key,
    required this.onVerClientes,
    required this.onVerPedidos,
  });

  @override
  State<DashboardPreventista> createState() => DashboardPreventistaState();
}

class DashboardPreventistaState extends State<DashboardPreventista>
    with WidgetsBindingObserver {
  /// Visitas de hoy por localidad. null = no cargaron todavía (o fallaron).
  Map<String, dynamic>? _visitas;
  bool _refrescando = false;
  DateTime? _ultimoRefresco;

  final _busquedaFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Las estadísticas ya llegaron con el usuario al abrir la app
      if (mounted) _cargarVisitas();
    });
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
    refrescar();
  }

  /// Vuelve a pedir todos los números. Lo que falla conserva lo anterior.
  Future<void> refrescar() async {
    if (_refrescando || !mounted) return;
    _refrescando = true;
    _ultimoRefresco = DateTime.now();
    final pedidos = context.read<PedidoProvider>();
    final notificaciones = context.read<NotificationProvider>();
    final auth = context.read<AuthProvider>();
    try {
      await Future.wait([
        auth.refrescarPreventistaStats(),
        pedidos.loadStats(refresh: true),
        notificaciones.loadStats(),
        _cargarVisitas(),
      ]);
    } finally {
      _refrescando = false;
    }
  }

  Future<void> _cargarVisitas() async {
    // El servidor solo las tiene para quien es preventista; a los demás les
    // responde 401, que la app toma como sesión vencida
    if (context.read<AuthProvider>().preventistaStats == null) return;
    final visitas = await context
        .read<VisitaProvider>()
        .obtenerEstadisticasLocalidades();
    if (mounted && visitas != null) setState(() => _visitas = visitas);
  }

  /// Abre una pantalla y, al volver, actualiza los números.
  Future<void> _abrir(String ruta) async {
    await Navigator.pushNamed(context, ruta);
    refrescar();
  }

  Future<void> _abrirPantalla(Widget pantalla) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => pantalla));
    refrescar();
  }

  void _buscarProductos() {
    _abrirPantalla(ProductListScreen(searchFocusNode: _busquedaFocus));
    // El campo recién acepta el foco cuando la pantalla ya existe
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _busquedaFocus.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final pedidos = context.watch<PedidoProvider>();
    final stats = auth.preventistaStats;
    final nombre = auth.user?.name.trim() ?? '';

    return RefreshIndicator(
      onRefresh: refrescar,
      color: HomeEstilo.acento(context),
      // El indicador sale por debajo de la barra fija
      edgeOffset: MediaQuery.paddingOf(context).top + HomeBarraSuperior.alto,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          HomeBarraSuperior(onBuscar: _buscarProductos),
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HomeCabecera(
                  nombre: nombre.isEmpty ? 'Usuario' : nombre,
                  subtitulo: stats == null
                      ? 'Así van los pedidos'
                      : 'Tus números de hoy',
                  stats: pedidos.stats,
                  cargandoStats: pedidos.isLoadingStats,
                  datos: stats == null
                      ? null
                      : [
                          (stats.proformasCredasHoy.total, 'Pedidos'),
                          (
                            stats.proformasEntregaSolicitadaHoy.total,
                            'Entregas',
                          ),
                          (stats.ventasAprobadas, 'Ventas'),
                        ],
                  onVerPedidos: widget.onVerPedidos,
                ),
                HomeAccesosRapidos(
                  accesos: [
                    HomeAcceso(
                      Icons.add_shopping_cart,
                      'Crear pedido',
                      () => _abrir('/products'),
                    ),
                    HomeAcceso(
                      Icons.people_outline,
                      'Clientes',
                      widget.onVerClientes,
                    ),
                    HomeAcceso(
                      Icons.receipt_long_outlined,
                      'Pedidos',
                      widget.onVerPedidos,
                    ),
                    HomeAcceso(
                      Icons.checklist_rtl,
                      'Orden del día',
                      () => _abrir('/orden-del-dia'),
                    ),
                  ],
                ),
                if (stats != null) ..._buildPreventista(stats),
                const SizedBox(height: 20),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: HomeEstilo.margen),
                  child: Text(
                    'Más opciones',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: HomeEstilo.margen,
                  ),
                  child: PerfilOpciones(_buildOpciones(auth)),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildPreventista(PreventistStats stats) {
    final visitas = _visitas;
    return [
      const SizedBox(height: 12),
      HomeTituloSeccion(
        titulo: 'Tus pedidos de hoy',
        accion: 'Ver todos',
        onAccion: widget.onVerPedidos,
      ),
      PreventistaPedidosHoy(stats),
      if (visitas != null && visitas.isNotEmpty) ...[
        const SizedBox(height: 12),
        HomeTituloSeccion(
          titulo: 'Visitas de hoy',
          accion: 'Orden del día',
          onAccion: () => _abrir('/orden-del-dia'),
        ),
        PreventistaVisitas(visitas),
      ],
      const SizedBox(height: 12),
      HomeTituloSeccion(
        titulo: 'Tus ventas del mes',
        accion: 'Ver reporte',
        onAccion: () => _abrir('/reporte-productos-vendidos'),
      ),
      PreventistaVentasMes(stats),
      const SizedBox(height: 12),
      HomeTituloSeccion(
        titulo: 'Tus clientes',
        accion: 'Ver todos',
        onAccion: widget.onVerClientes,
      ),
      PreventistaClientes(stats),
    ];
  }

  List<Widget> _buildOpciones(AuthProvider auth) {
    final roles = auth.user?.roles ?? const <String>[];
    final esChofer = roles.any((r) => r.toLowerCase() == 'chofer');

    return [
      PerfilOpcion(
        icono: Icons.history,
        color: Colors.indigo,
        titulo: 'Historial de visitas',
        detalle: 'Las registradas a los clientes',
        onTap: () => _abrirPantalla(const MisVisitasHistorialScreen()),
      ),
      if (auth.hasPermission('ventas.index.app'))
        PerfilOpcion(
          icono: Icons.receipt_long_outlined,
          color: Colors.teal,
          titulo: 'Ventas',
          detalle: 'Listado completo',
          onTap: () => _abrir('/ventas-list'),
        ),
      if (auth.hasPermission('cuentas_por_cobrar.index.app'))
        PerfilOpcion(
          icono: Icons.account_balance_wallet_outlined,
          color: Colors.red,
          titulo: 'Cuentas por cobrar',
          detalle: 'Lo que deben los clientes',
          onTap: () => _abrir('/cuentas-por-cobrar-list'),
        ),
      if (auth.hasPermission('entregas.index.app') || esChofer)
        PerfilOpcion(
          icono: Icons.local_shipping_outlined,
          color: Colors.blue,
          titulo: 'Entregas',
          detalle: 'Ver todas',
          onTap: () =>
              _abrirPantalla(const EntregasAsignadasScreen(showAppBar: true)),
        ),
      if (auth.hasPermission('prestamos.index.app'))
        PerfilOpcion(
          icono: Icons.inventory_outlined,
          color: Colors.orange,
          titulo: 'Préstamos',
          detalle: 'Ver asignados',
          onTap: () =>
              _abrirPantalla(const PrestamosAsignadosScreen(showAppBar: true)),
        ),
      PerfilOpcion(
        icono: Icons.bar_chart,
        color: Colors.green,
        titulo: 'Reporte de ventas',
        detalle: 'Productos vendidos por fecha',
        onTap: () => _abrir('/reporte-productos-vendidos'),
      ),
      PerfilOpcion(
        icono: Icons.file_download_outlined,
        color: AppColors.secondary,
        titulo: 'Lista de precios y stock',
        detalle: 'Descargar o compartir con clientes',
        onTap: () => StockDownloadService(context).mostrarOpcionesDescargar(),
      ),
    ];
  }
}
