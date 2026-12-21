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
import '../pedidos/widgets/pedidos_filtros.dart';
import '../products/widgets/catalogo_grilla.dart';
import '../visitas/widgets/orden_hojas.dart';
import '../visitas/widgets/orden_piezas.dart';
import 'entregas_asignadas/widgets/entrega_card.dart';
import 'widgets/prestamo_piezas.dart' show avisarPrestamo;

/// Las entregas del chofer, la última primero. A un administrador el servidor
/// le da las de todos.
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
    ('En curso', _enCurso),
    ('Por cargar', 'PREPARACION_CARGA'),
    ('Listas', 'LISTO_PARA_ENTREGA'),
    ('En camino', 'EN_TRANSITO'),
    ('Entregadas', 'ENTREGADO'),
    ('Canceladas', 'CANCELADA'),
    ('Todas', null),
  ];

  final _busqueda = TextEditingController();
  Timer? _espera;

  /// Lo que se buscó, que puede no ser aún lo escrito.
  String _buscado = '';

  /// El que se eligió; adentro, null = todos. Sin elegir se ven las que están
  /// en curso, y al buscar, las de cualquier estado.
  ({String? codigo})? _estadoElegido;
  DateTimeRange? _fechas;
  Localidad? _localidad;
  PedidosPersonas _quien = (preventista: null, creador: null);

  /// Para elegir preventista y creador; null = aún no se cargaron.
  PersonasParaFiltrar? _personas;

  bool get _conPersonas => _quien.preventista != null || _quien.creador != null;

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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // El detalle de la entrega usa los estados que quedan guardados
      context.read<EstadoLogisticoProvider>().obtenerTodosLosEstados();
      context.read<LocalidadProvider>().obtenerLocalidades();
      // Para mostrar los nombres de los filtros elegidos
      _cargarPersonas();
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
    _espera?.cancel();
    _busqueda.dispose();
    super.dispose();
  }

  String? get _estado => _estadoElegido != null
      ? _estadoElegido!.codigo
      : (_buscado.isEmpty ? _enCurso : null);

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

  void _quitarFiltros() => _filtrar(() {
    _busqueda.clear();
    _estadoElegido = null;
    _fechas = null;
    _localidad = null;
    _quien = (preventista: null, creador: null);
  });

  /// Muestra las que están en curso, sin otros filtros.
  void verEnCurso() {
    if (_estado != _enCurso ||
        _fechas != null ||
        _localidad != null ||
        _conPersonas) {
      _quitarFiltros();
    }
  }

  void _alEscribir(String texto) {
    setState(() {}); // el botón de borrar
    _espera?.cancel();
    if (texto.trim() == _buscado) return;
    _espera = Timer(const Duration(milliseconds: 400), () => _filtrar(() {}));
  }

  Future<void> _elegirFechas() async {
    final hoy = DateUtils.dateOnly(DateTime.now());
    final ayer = DateUtils.addDaysToDate(hoy, -1);
    final rapidas = <(String, DateTimeRange?)>[
      ('Todas las fechas', null),
      ('Hoy', DateTimeRange(start: hoy, end: hoy)),
      ('Ayer', DateTimeRange(start: ayer, end: ayer)),
      (
        'Últimos 7 días',
        DateTimeRange(start: DateUtils.addDaysToDate(hoy, -6), end: hoy),
      ),
      (
        'Este mes',
        DateTimeRange(start: DateTime(hoy.year, hoy.month), end: hoy),
      ),
    ];
    // Un rango imposible hace de "elegir otras"
    final otras = DateTimeRange(start: DateTime(2000), end: DateTime(2000));
    final opcion = await elegirOpcion<DateTimeRange?>(
      context,
      titulo: 'Fecha de la entrega',
      opciones: [...rapidas, ('Otras fechas', otras)],
      elegida: _fechas == null || rapidas.any((r) => r.$2 == _fechas)
          ? _fechas
          : otras,
    );
    if (opcion == null || !mounted) return;
    var fechas = opcion.valor;
    if (fechas == otras) {
      fechas = await showDateRangePicker(
        context: context,
        initialDateRange: _fechas,
        firstDate: DateTime(2020),
        lastDate: hoy,
      );
      if (fechas == null || !mounted) return;
    }
    _filtrar(() => _fechas = fechas);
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
                TextField(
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
                const SizedBox(height: 12),
                _buildFiltros(),
                const SizedBox(height: 12),
                Text(
                  _titulo,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          _buildEntregas(context),
        ],
      ),
    ),
  );

  Widget _buildFiltros() {
    Widget fila(List<Widget> chips) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(children: chips),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        fila([
          for (final (nombre, codigo) in _estados)
            FiltroChip(
              nombre: nombre,
              activo: codigo == _estado,
              onTap: () => _filtrar(() => _estadoElegido = (codigo: codigo)),
            ),
        ]),
        const SizedBox(height: 8),
        fila([
          FiltroChip(
            nombre: _textoFechas,
            activo: _fechas != null,
            icono: Icons.expand_more,
            onTap: _elegirFechas,
          ),
          FiltroChip(
            nombre: _localidad?.nombre ?? 'Todas las localidades',
            activo: _localidad != null,
            icono: Icons.expand_more,
            onTap: _elegirLocalidad,
          ),
        ]),
        const SizedBox(height: 8),
        PersonasFiltro(
          elegidas: _quien,
          personas: _personas,
          cargar: _cargarPersonas,
          onCambio: (quien) => _filtrar(() => _quien = quien),
        ),
      ],
    );
  }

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

  /// "En curso · 12 entregas"
  String get _titulo {
    final estado = _estados.firstWhere((e) => e.$2 == _estado).$1;
    return _entregas == null
        ? estado
        : '$estado · $_total ${_total == 1 ? 'entrega' : 'entregas'}';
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
      final sinFiltros =
          _estado == _enCurso &&
          _fechas == null &&
          _localidad == null &&
          !_conPersonas;
      return SliverFillRemaining(
        hasScrollBody: false,
        child: CatalogoMensaje(
          icono: Icons.local_shipping_outlined,
          titulo: sinFiltros ? 'Sin entregas en curso' : 'Sin resultados',
          detalle: sinFiltros
              ? 'Aparecerán aquí cuando se asignen'
              : 'Ninguna entrega cumple lo que buscas',
          accion: sinFiltros ? 'Actualizar' : 'Quitar filtros',
          onAccion: sinFiltros ? () => _filtrar(() {}) : _quitarFiltros,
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
