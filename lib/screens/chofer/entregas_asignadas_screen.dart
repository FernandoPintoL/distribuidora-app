import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../services/pedido_service.dart' show PersonasParaFiltrar;
import '../../widgets/widgets.dart';
import '../cliente/widgets/home/filtro_chip.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../pedidos/widgets/entrega_piezas.dart' show BotonSuave;
import '../pedidos/widgets/pedido_estado_etiqueta.dart' show EstadoEtiqueta;
import '../pedidos/widgets/pedidos_filtros.dart';
import '../products/widgets/catalogo_grilla.dart';
import '../visitas/widgets/orden_hojas.dart';
import '../visitas/widgets/orden_piezas.dart';
import 'entregas_asignadas/widgets/entrega_card.dart';
import 'ventas_mapa_screen.dart';
import 'widgets/prestamo_piezas.dart' show avisarPrestamo;

/// Las entregas del chofer, la última primero; empieza con las de hoy. Al
/// preventista el servidor le da también las que llevan sus ventas, y a un
/// administrador, las de todos.
class EntregasAsignadasScreen extends StatefulWidget {
  final bool showAppBar;

  /// El inicio lo enfoca al llevar al buscador.
  final FocusNode? busquedaFocus;

  const EntregasAsignadasScreen({
    super.key,
    this.showAppBar = false,
    this.busquedaFocus,
  });

  @override
  State<EntregasAsignadasScreen> createState() =>
      EntregasAsignadasScreenState();
}

class EntregasAsignadasScreenState extends State<EntregasAsignadasScreen> {
  static const _enCurso = FiltroEntregas.enCurso;
  static const _estados = [
    ('Todas', null),
    ('En curso', _enCurso),
    ('Por cargar', 'PREPARACION_CARGA'),
    ('Listas', 'LISTO_PARA_ENTREGA'),
    ('En tránsito', 'EN_TRANSITO'),
    ('Entregadas', 'ENTREGADO'),
    ('Canceladas', 'CANCELADA'),
  ];

  final _busqueda = TextEditingController();
  Timer? _espera;

  /// Lo que se buscó, que puede no ser aún lo escrito.
  String _buscado = '';

  /// null = todos.
  String? _estado;

  /// Las que se eligieron; adentro, null = todas. Sin elegir se ven las de
  /// hoy, y al buscar, las de cualquier día.
  ({DateTimeRange? rango})? _fechasElegidas;
  Localidad? _localidad;
  PedidosPersonas _quien = (preventista: null, creador: null);

  /// Para elegir preventista y creador; null = aún no se cargaron.
  PersonasParaFiltrar? _personas;

  /// Muestra localidad, preventista y creador.
  bool _verMas = false;

  int get _filtrosDeMas =>
      [_localidad, _quien.preventista, _quien.creador].nonNulls.length;

  bool get _hayFiltros =>
      _estado != null ||
      _fechas != _dias(0, 0) ||
      _buscado.isNotEmpty ||
      _filtrosDeMas > 0;

  /// Las de los últimos días que siguen en curso: no salen entre las de hoy.
  int _anteriores = 0;

  /// Cuándo se cargó la lista, para no mostrar como de hoy las de ayer.
  DateTime _cargado = DateTime.now();
  late final AppLifecycleListener _alVolver;

  /// null = cargando.
  List<Entrega>? _entregas;
  int _total = 0;
  int _pagina = 1;
  bool _hayMas = false;
  bool _cargandoMas = false;
  String? _error;
  bool _errorMas = false;

  /// Para descartar una respuesta vieja si ya se cambiaron los filtros.
  int _pedido = 0;

  @override
  void initState() {
    super.initState();
    _alVolver = AppLifecycleListener(
      onResume: () {
        if (!DateUtils.isSameDay(_cargado, DateTime.now())) _filtrar(() {});
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // El detalle de la entrega usa los estados que quedan guardados
      context.read<EstadoLogisticoProvider>().obtenerTodosLosEstados();
      context.read<LocalidadProvider>().obtenerLocalidades();
      // Para mostrar los nombres de los filtros elegidos
      _cargarPersonas();
      VentasMapaScreen.preparar();
    });
    _cargar();
  }

  Future<PersonasParaFiltrar?> _cargarPersonas() async {
    final personas =
        _personas ??
        await context.read<EntregaProvider>().personasParaFiltrar();
    if (mounted && personas != null && _personas == null) {
      setState(() => _personas = personas);
    }
    return personas;
  }

  @override
  void dispose() {
    _alVolver.dispose();
    _espera?.cancel();
    _busqueda.dispose();
    super.dispose();
  }

  static DateTimeRange _dias(int desde, int hasta) {
    final hoy = DateUtils.dateOnly(DateTime.now());
    return DateTimeRange(
      start: DateUtils.addDaysToDate(hoy, desde),
      end: DateUtils.addDaysToDate(hoy, hasta),
    );
  }

  DateTimeRange? get _fechas => _fechasElegidas != null
      ? _fechasElegidas!.rango
      : (_buscado.isEmpty ? _dias(0, 0) : null);

  Future<ApiResponse<PaginaEntregas>> _pedir(int pagina) =>
      context.read<EntregaProvider>().obtenerEntregas(
        FiltroEntregas(
          pagina: pagina,
          estado: _estado,
          busqueda: _buscado,
          desde: _fechas?.start,
          hasta: _fechas?.end,
          localidadId: _localidad?.id,
          preventistaId: _quien.preventista,
          creadorId: _quien.creador,
        ),
      );

  /// Vuelve a pedir la lista sin sacar lo que hay en pantalla.
  Future<void> recargar() => _cargar();

  Future<void> _cargar() async {
    final pedido = ++_pedido;
    _cargado = DateTime.now();
    _contarAnteriores();
    final respuesta = await _pedir(1);
    if (!mounted || pedido != _pedido) return;
    final pagina = respuesta.success ? respuesta.data : null;
    if (pagina == null && _entregas != null) {
      setState(() => _cargandoMas = false);
      avisarPrestamo(context, 'No se pudo actualizar', error: true);
      return;
    }
    setState(() {
      _error = pagina == null ? respuesta.message : null;
      _entregas = pagina?.entregas;
      _total = pagina?.total ?? 0;
      _hayMas = pagina?.hayMas ?? false;
      _pagina = 1;
      _cargandoMas = false;
      _errorMas = false;
    });
  }

  Future<void> _contarAnteriores() async {
    final dias = _dias(-7, -1);
    final respuesta = await context.read<EntregaProvider>().obtenerEntregas(
      FiltroEntregas(
        estado: _enCurso,
        desde: dias.start,
        hasta: dias.end,
        porPagina: 1,
      ),
    );
    // Si falla queda el número que había
    final total = respuesta.success ? respuesta.data?.total : null;
    if (mounted && total != null) setState(() => _anteriores = total);
  }

  void _verAnteriores() => _filtrar(() {
    _estado = _enCurso;
    _fechasElegidas = (rango: _dias(-7, -1));
  });

  Future<void> _cargarMas() async {
    if (_cargandoMas || !_hayMas) return;
    final pedido = _pedido;
    setState(() {
      _cargandoMas = true;
      _errorMas = false;
    });
    final respuesta = await _pedir(_pagina + 1);
    if (!mounted || pedido != _pedido) return;
    final pagina = respuesta.success ? respuesta.data : null;
    setState(() {
      _cargandoMas = false;
      _errorMas = pagina == null;
      if (pagina == null) return;
      _pagina++;
      _hayMas = pagina.hayMas;
      // Si entró una entrega nueva, la página que sigue repite alguna
      final vistas = {for (final entrega in _entregas!) entrega.id};
      _entregas = [
        ..._entregas!,
        for (final entrega in pagina.entregas)
          if (!vistas.contains(entrega.id)) entrega,
      ];
    });
  }

  /// Aplica un filtro y pide las entregas de nuevo.
  void _filtrar(VoidCallback cambio) {
    _espera?.cancel();
    setState(() {
      cambio();
      _buscado = _busqueda.text.trim();
      _entregas = null;
      _cargandoMas = false;
      _error = null;
    });
    _cargar();
  }

  void _limpiar() {
    _busqueda.clear();
    _estado = null;
    _fechasElegidas = null;
    _localidad = null;
    _quien = (preventista: null, creador: null);
  }

  void _quitarFiltros() => _filtrar(_limpiar);

  /// Muestra las que están en curso, de cualquier día.
  void verEnCurso() => _filtrar(() {
    _limpiar();
    _estado = _enCurso;
    _fechasElegidas = (rango: null);
  });

  void _alEscribir(String texto) {
    setState(() {}); // el botón de borrar
    _espera?.cancel();
    if (texto.trim() == _buscado) return;
    _espera = Timer(const Duration(milliseconds: 400), () => _filtrar(() {}));
  }

  Future<void> _elegirFechas() async {
    final fechas = await showDateRangePicker(
      context: context,
      initialDateRange: _fechas,
      firstDate: DateTime(2020),
      lastDate: DateUtils.dateOnly(DateTime.now()),
    );
    if (fechas == null || !mounted) return;
    _filtrar(() => _fechasElegidas = (rango: fechas));
  }

  Future<void> _elegirLocalidad() async {
    final opcion = await elegirOpcion<int?>(
      context,
      titulo: 'Localidad',
      opciones: [
        ('Todas las localidades', null),
        for (final localidad in context.read<LocalidadProvider>().localidades)
          (localidad.nombre, localidad.id),
      ],
      elegida: _localidad?.id,
    );
    if (opcion == null || !mounted) return;
    final localidades = context.read<LocalidadProvider>().localidades;
    _filtrar(
      () => _localidad = localidades
          .where((localidad) => localidad.id == opcion.valor)
          .firstOrNull,
    );
  }

  Future<void> _abrir(Entrega entrega) async {
    await Navigator.pushNamed(
      context,
      '/chofer/entrega-detalle',
      arguments: entrega.id,
    );
    // Allí pudo cambiar de estado
    if (mounted) recargar();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: widget.showAppBar
        ? const CustomGradientAppBar(title: 'Entregas')
        : null,
    body: RefreshIndicator(
      onRefresh: _cargar,
      color: HomeEstilo.acento(context),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            sliver: SliverList.list(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _busqueda,
                        focusNode: widget.busquedaFocus,
                        textInputAction: TextInputAction.search,
                        onChanged: _alEscribir,
                        onSubmitted: (_) => _filtrar(() {}),
                        decoration: InputDecoration(
                          hintText: 'Cliente, entrega o venta',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: _busqueda.text.isEmpty
                              ? null
                              : IconButton(
                                  onPressed: () => _filtrar(_busqueda.clear),
                                  tooltip: 'Borrar',
                                  icon: const Icon(Icons.close),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _buildBotonFiltros(),
                  ],
                ),
                const SizedBox(height: 12),
                _buildFiltros(),
                const SizedBox(height: 12),
                _buildTitulo(),
                if (!_hayFiltros && _anteriores > 0) _buildAnteriores(),
              ],
            ),
          ),
          _buildEntregas(context),
        ],
      ),
    ),
  );

  Widget _buildBotonFiltros() => IconButton.outlined(
    onPressed: () => setState(() => _verMas = !_verMas),
    isSelected: _verMas,
    tooltip: _verMas ? 'Ocultar filtros' : 'Más filtros',
    style: IconButton.styleFrom(minimumSize: const Size.square(48)),
    icon: Badge.count(
      count: _filtrosDeMas,
      isLabelVisible: _filtrosDeMas > 0,
      child: const Icon(Icons.tune),
    ),
  );

  Widget _buildFiltros() {
    Widget fila(List<Widget> chips) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(children: chips),
    );
    final rapidas = [
      ('Hoy', _dias(0, 0)),
      ('Ayer', _dias(-1, -1)),
      ('7 días', _dias(-6, 0)),
      ('Todas las fechas', null),
    ];
    final otras = !rapidas.any((r) => r.$2 == _fechas);
    final colores = {
      for (final estado
          in context
              .watch<EstadoLogisticoProvider>()
              .obtenerEstadosPorCategoria('entrega'))
        estado.codigo: EstadoEtiqueta.colorDe(estado.color),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        fila([
          for (final (nombre, rango) in rapidas)
            FiltroChip(
              nombre: nombre,
              activo: rango == _fechas,
              onTap: () => _filtrar(() => _fechasElegidas = (rango: rango)),
            ),
          FiltroChip(
            nombre: otras ? _textoFechas : 'Otras fechas',
            activo: otras,
            icono: Icons.expand_more,
            onTap: _elegirFechas,
          ),
        ]),
        const SizedBox(height: 8),
        fila([
          for (final (nombre, codigo) in _estados)
            FiltroChip(
              nombre: nombre,
              activo: codigo == _estado,
              color: colores[codigo],
              onTap: () => _filtrar(() => _estado = codigo),
            ),
        ]),
        if (_verMas) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: FiltroChip(
              nombre: _localidad?.nombre ?? 'Localidad',
              activo: _localidad != null,
              icono: Icons.expand_more,
              onTap: _elegirLocalidad,
            ),
          ),
          const SizedBox(height: 6),
          PersonasFiltro(
            elegidas: _quien,
            personas: _personas,
            cargar: _cargarPersonas,
            onCambio: (quien) => _filtrar(() => _quien = quien),
          ),
        ],
      ],
    );
  }

  Widget _buildTitulo() => Row(
    children: [
      Expanded(
        child: Text(
          _titulo,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      if (_hayFiltros)
        TextButton(
          onPressed: _quitarFiltros,
          style: TextButton.styleFrom(
            foregroundColor: HomeEstilo.acento(context),
          ),
          child: const Text('Quitar filtros'),
        ),
      IconButton(
        // Apagado mientras carga
        onPressed: _entregas == null && _error == null
            ? null
            : () => _filtrar(() {}),
        tooltip: 'Recargar',
        icon: const Icon(Icons.refresh),
      ),
    ],
  );

  Widget _buildAnteriores() => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: BotonSuave(
      Icons.history,
      '$_anteriores en curso de días anteriores',
      onTap: _verAnteriores,
    ),
  );

  String get _textoFechas {
    final fechas = _fechas;
    if (fechas == null) return 'Todas las fechas';
    String dia(DateTime fecha) =>
        '${diaMes(fecha)}'
        '${fecha.year == DateTime.now().year ? '' : ' de ${fecha.year}'}';
    return fechas.start == fechas.end
        ? diaRelativo(fechas.start)
        : 'Del ${dia(fechas.start)} al ${dia(fechas.end)}';
  }

  /// "Hoy · En curso · 12 entregas"
  String get _titulo {
    return [
      _textoFechas,
      if (_estado != null) _estados.firstWhere((e) => e.$2 == _estado).$1,
      if (_entregas != null) '$_total ${_total == 1 ? 'entrega' : 'entregas'}',
    ].join(' · ');
  }

  Widget _buildEntregas(BuildContext context) {
    if (_error != null) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: CatalogoMensaje(
          icono: Icons.cloud_off_outlined,
          titulo: 'No se pudieron cargar las entregas',
          detalle: _error,
          accion: 'Reintentar',
          onAccion: () => _filtrar(() {}),
        ),
      );
    }
    final entregas = _entregas;
    if (entregas == null) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: CircularProgressIndicator(color: HomeEstilo.acento(context)),
          ),
        ),
      );
    }
    if (entregas.isEmpty) {
      final (titulo, detalle, accion, onAccion) = !_hayFiltros
          ? (
              'Sin entregas para hoy',
              'Aparecerán aquí cuando se asignen',
              'Ver las que están en curso',
              verEnCurso,
            )
          : _fechas != null
          ? (
              'Sin resultados',
              'Ninguna entrega de esas fechas cumple lo que buscas',
              'Buscar en todas las fechas',
              () => _filtrar(() => _fechasElegidas = (rango: null)),
            )
          : (
              'Sin resultados',
              'Ninguna entrega cumple lo que buscas',
              'Quitar filtros',
              _quitarFiltros,
            );
      return SliverFillRemaining(
        hasScrollBody: false,
        child: CatalogoMensaje(
          icono: Icons.local_shipping_outlined,
          titulo: titulo,
          detalle: detalle,
          accion: accion,
          onAccion: onAccion,
        ),
      );
    }

    return SliverPadding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      sliver: SliverList.builder(
        itemCount: entregas.length + (_hayMas ? 1 : 0),
        itemBuilder: (context, i) {
          if (i == entregas.length) return _buildMas(context);
          final entrega = entregas[i];
          return Padding(
            key: ValueKey(entrega.id),
            padding: const EdgeInsets.only(bottom: 10),
            child: EntregaCard(
              entrega,
              onTap: () => _abrir(entrega),
              usuarioId: context.read<AuthProvider>().user?.id,
            ),
          );
        },
      ),
    );
  }

  /// El final de la lista: al llegar se pide la página que sigue.
  Widget _buildMas(BuildContext context) {
    if (_errorMas) {
      return BotonSuave(
        Icons.refresh,
        'No se pudo cargar más. Reintentar',
        onTap: _cargarMas,
      );
    }
    if (!_cargandoMas) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _cargarMas();
      });
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: CircularProgressIndicator(color: HomeEstilo.acento(context)),
      ),
    );
  }
}
