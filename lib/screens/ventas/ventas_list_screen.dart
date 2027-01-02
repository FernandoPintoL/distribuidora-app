import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../services/pedido_service.dart' show PersonasParaFiltrar;
import '../../widgets/widgets.dart';
import '../chofer/widgets/prestamo_piezas.dart' show avisarPrestamo;
import '../cliente/widgets/home/filtro_chip.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../pedidos/widgets/entrega_piezas.dart' show BotonSuave;
import '../pedidos/widgets/pedido_estado_etiqueta.dart';
import '../pedidos/widgets/pedidos_filtros.dart';
import '../products/widgets/catalogo_grilla.dart';
import '../visitas/widgets/orden_piezas.dart';
import 'widgets/venta_card.dart';

/// Las ventas, la última primero. A un cliente el servidor le da solo las suyas.
class VentasListScreen extends StatefulWidget {
  const VentasListScreen({super.key});

  @override
  State<VentasListScreen> createState() => _VentasListScreenState();
}

class _VentasListScreenState extends State<VentasListScreen> {
  static const _pagos = [
    ('Todas', null),
    ('Sin pagar', 'PENDIENTE'),
    ('Pago parcial', 'PARCIAL'),
    ('Pagadas', 'PAGADO'),
  ];

  final _busqueda = TextEditingController();
  Timer? _espera;

  /// Lo que se buscó, que puede no ser aún lo escrito.
  String _buscado = '';
  String? _pago;

  /// Código de EtapaPedido, o 'atrasados': solo filtra así el cliente.
  String? _etapa;
  Map<String, dynamic>? _porEtapa;
  PedidosPersonas _quien = (preventista: null, creador: null);

  /// Para elegir preventista y creador; null = aún no se cargaron.
  PersonasParaFiltrar? _personas;

  bool get _soloMias =>
      _quien.preventista != null && _quien.preventista == _usuarioId;

  /// Las que se eligieron; adentro, null = todas. Sin elegir se ven las de hoy,
  /// y al buscar, las de cualquier fecha.
  ({DateTimeRange? rango})? _elegidas;

  late final int? _usuarioId;
  late final bool _esCliente;
  late final bool _esPreventista;

  /// null = cargando.
  List<Venta>? _ventas;
  int _total = 0;
  int _pagina = 1;
  bool _hayMas = false;
  bool _cargandoMas = false;
  String? _error;
  bool _errorMas = false;

  /// Para descartar una respuesta vieja si ya se cambiaron los filtros.
  int _pedido = 0;

  late final StreamSubscription<void> _cambios;

  /// Junta los avisos seguidos: una entrega cambia muchas ventas a la vez.
  Timer? _refresco;
  bool _refrescando = false;

  @override
  void initState() {
    super.initState();
    final usuario = context.read<AuthProvider>().user;
    final roles = (usuario?.roles ?? const <String>[]).map(
      (rol) => rol.toLowerCase(),
    );
    _usuarioId = usuario?.id;
    _esCliente = roles.contains('cliente');
    _esPreventista = roles.contains('preventista');
    _cargar();
    _cambios = context.read<VentasProvider>().cambios.listen(
      (_) => _programarRefresco(),
    );
    // Para mostrar los nombres de los filtros elegidos
    if (!_esCliente) _cargarPersonas();
  }

  Future<PersonasParaFiltrar?> _cargarPersonas() async {
    final personas =
        _personas ?? await context.read<VentasProvider>().personasParaFiltrar();
    if (mounted && personas != null && _personas == null) {
      setState(() => _personas = personas);
    }
    return personas;
  }

  @override
  void dispose() {
    _espera?.cancel();
    _cambios.cancel();
    _refresco?.cancel();
    _busqueda.dispose();
    super.dispose();
  }

  static List<(String, DateTimeRange?)> get _rapidas {
    final hoy = DateUtils.dateOnly(DateTime.now());
    final ayer = DateUtils.addDaysToDate(hoy, -1);
    DateTimeRange desde(DateTime inicio, [DateTime? fin]) =>
        DateTimeRange(start: inicio, end: fin ?? hoy);
    return [
      ('Hoy', desde(hoy)),
      ('Todas las fechas', null),
      ('Ayer', desde(ayer, ayer)),
      ('Últimos 7 días', desde(DateUtils.addDaysToDate(hoy, -6))),
      ('Este mes', desde(DateTime(hoy.year, hoy.month))),
    ];
  }

  /// null = todas las fechas.
  DateTimeRange? get _fechas {
    final elegidas = _elegidas;
    if (elegidas != null) return elegidas.rango;
    return _esCliente || _buscado.isNotEmpty ? null : _rapidas.first.$2;
  }

  Future<ApiResponse<PaginaVentas>> _pedir(int pagina) {
    final fechas = _fechas;
    return context.read<VentasProvider>().obtenerVentas(
      pagina: pagina,
      estadoPago: _pago,
      busqueda: _buscado,
      desde: fechas?.start,
      hasta: fechas?.end,
      preventistaId: _quien.preventista,
      creadorId: _quien.creador,
      etapa: _etapa,
    );
  }

  Future<void> _cargar() async {
    final pedido = ++_pedido;
    final respuesta = await _pedir(1);
    if (!mounted || pedido != _pedido) return;
    final pagina = respuesta.success ? respuesta.data : null;
    if (pagina == null && _ventas != null) {
      // Se conserva lo que ya está en pantalla
      setState(() => _cargandoMas = false);
      avisarPrestamo(context, 'No se pudo actualizar', error: true);
      return;
    }
    setState(() {
      _error = pagina == null ? respuesta.message : null;
      _ventas = pagina?.ventas;
      _total = pagina?.total ?? 0;
      _porEtapa = pagina?.porEtapa ?? _porEtapa;
      _hayMas = pagina?.hayMas ?? false;
      _pagina = 1;
      _cargandoMas = false;
      _errorMas = false;
    });
  }

  void _programarRefresco() =>
      _refresco ??= Timer(const Duration(seconds: 1), _refrescar);

  /// Trae de nuevo las páginas que ya se ven, sin mostrar carga ni mover la
  /// lista. Si falla, queda lo que está en pantalla.
  Future<void> _refrescar() async {
    _refresco = null;
    if (_error != null) return;
    if (_ventas == null || _cargandoMas || _refrescando) {
      return _programarRefresco();
    }
    final pedido = _pedido;
    final paginas = _pagina;
    final ventas = <int, Venta>{};
    PaginaVentas? ultima;
    _refrescando = true;
    for (var i = 1; i <= paginas; i++) {
      final respuesta = await _pedir(i);
      ultima = respuesta.success ? respuesta.data : null;
      if (!mounted) return;
      if (ultima == null || pedido != _pedido) break;
      for (final venta in ultima.ventas) {
        ventas[venta.id] = venta;
      }
      if (!ultima.hayMas) break;
    }
    _refrescando = false;
    final pagina = ultima;
    if (pagina == null || pedido != _pedido) return;
    // Mientras tanto se pidió otra página: esta copia quedaría corta
    if (_cargandoMas || paginas != _pagina) return _programarRefresco();
    setState(() {
      _ventas = ventas.values.toList();
      _total = pagina.total;
      _porEtapa = pagina.porEtapa;
      _hayMas = pagina.hayMas;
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
      // Si entró una venta nueva, la página que sigue repite alguna
      final vistas = {for (final venta in _ventas!) venta.id};
      _ventas = [
        ..._ventas!,
        for (final venta in pagina.ventas)
          if (!vistas.contains(venta.id)) venta,
      ];
    });
  }

  /// Aplica un filtro y pide las ventas de nuevo.
  void _filtrar(VoidCallback cambio) {
    _espera?.cancel();
    setState(() {
      cambio();
      _buscado = _busqueda.text.trim();
      _ventas = null;
      _cargandoMas = false;
      _error = null;
    });
    _cargar();
  }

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
    if (fechas != null && mounted) {
      _filtrar(() => _elegidas = (rango: fechas));
    }
  }

  void _abrir(Venta venta) =>
      Navigator.pushNamed(context, '/venta-detalle', arguments: venta.id);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: CustomGradientAppBar(
      title: _esCliente ? 'Mis compras' : 'Ventas',
      actions: [
        IconButton(
          // Apagado mientras carga
          onPressed: _ventas == null && _error == null
              ? null
              : () => _filtrar(() {}),
          tooltip: 'Recargar',
          color: Colors.white,
          disabledColor: Colors.white54,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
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
                if (_esCliente) ...[
                  Text(
                    'Tus pedidos ya aprobados y lo que compraste directamente. '
                    'Lo que espera aprobación está en "Mis pedidos".',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: HomeEstilo.textoSuave(context),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                _buildBusqueda(),
                const SizedBox(height: 12),
                _buildFiltros(),
                const SizedBox(height: 12),
                _buildTitulo(),
              ],
            ),
          ),
          _buildVentas(context),
        ],
      ),
    ),
  );

  Widget _buildBusqueda() => TextField(
    controller: _busqueda,
    textInputAction: TextInputAction.search,
    onChanged: _alEscribir,
    onSubmitted: (_) => _filtrar(() {}),
    decoration: InputDecoration(
      hintText: _esCliente ? 'Número de compra' : 'Cliente, NIT o número',
      prefixIcon: const Icon(Icons.search),
      suffixIcon: _busqueda.text.isEmpty
          ? null
          : IconButton(
              onPressed: () => _filtrar(_busqueda.clear),
              tooltip: 'Borrar',
              icon: const Icon(Icons.close),
            ),
    ),
  );

  Widget _buildFiltros() {
    final rapidas = _rapidas;
    final elegida = rapidas.indexWhere((r) => r.$2 == _fechas);

    Widget fila(List<Widget> chips) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(children: chips),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_esCliente) ...[
          fila([
            FiltroChip(
              nombre: 'Todas',
              activo: _etapa == null,
              onTap: () => _filtrar(() => _etapa = null),
            ),
            for (final (nombre, codigo, color) in [
              ('Atrasadas', EtapaPedido.atrasados, '#EA580C'),
              for (final etapa in EtapaPedido.values)
                if (etapa != EtapaPedido.porAprobar)
                  (etapa.nombre, etapa.codigo, etapa.color),
            ])
              FiltroChip(
                nombre: nombre,
                activo: codigo == _etapa,
                color: EstadoEtiqueta.colorDe(color),
                // Cuentan todas: con otro filtro no coinciden con la lista
                cantidad: _fechas == null && _pago == null && _buscado.isEmpty
                    ? (_porEtapa?[codigo])?.toString()
                    : null,
                onTap: () => _filtrar(() => _etapa = codigo),
              ),
          ]),
          const SizedBox(height: 8),
        ],
        fila([
          for (final (i, (nombre, rango)) in rapidas.indexed)
            FiltroChip(
              nombre: nombre,
              activo: i == elegida,
              onTap: () => _filtrar(() => _elegidas = (rango: rango)),
            ),
          FiltroChip(
            nombre: 'Otras fechas',
            activo: elegida < 0,
            icono: Icons.expand_more,
            onTap: _elegirFechas,
          ),
        ]),
        const SizedBox(height: 8),
        fila([
          if (_esPreventista)
            FiltroChip(
              nombre: 'Solo las mías',
              activo: _soloMias,
              icono: _soloMias ? Icons.check : null,
              onTap: () => _filtrar(
                () => _quien = (
                  preventista: _soloMias ? null : _usuarioId,
                  creador: _quien.creador,
                ),
              ),
            ),
          for (final (nombre, pago) in _pagos)
            FiltroChip(
              // Las etapas ya tienen su "Todas"
              nombre: _esCliente && pago == null ? 'Cualquier pago' : nombre,
              activo: pago == _pago,
              onTap: () => _filtrar(() => _pago = pago),
            ),
        ]),
        if (!_esCliente) ...[
          const SizedBox(height: 8),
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

  /// "Hoy · 12 ventas"
  Widget _buildTitulo() {
    final fechas = _fechas;
    final cuando = fechas == null
        ? 'Todas las fechas'
        : fechas.start == fechas.end
        ? diaRelativo(fechas.start)
        : 'Del ${_dia(fechas.start)} al ${_dia(fechas.end)}';
    final cosa = _esCliente ? 'compra' : 'venta';

    return Text(
      _ventas == null
          ? cuando
          : '$cuando · $_total ${_total == 1 ? cosa : '${cosa}s'}',
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
    );
  }

  static String _dia(DateTime fecha) =>
      '${diaMes(fecha)}'
      '${fecha.year == DateTime.now().year ? '' : ' de ${fecha.year}'}';

  Widget _buildVentas(BuildContext context) {
    if (_error != null) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: CatalogoMensaje(
          icono: Icons.cloud_off_outlined,
          titulo:
              'No se pudieron cargar las ${_esCliente ? 'compras' : 'ventas'}',
          detalle: _error,
          accion: 'Reintentar',
          onAccion: () => _filtrar(() {}),
        ),
      );
    }
    final ventas = _ventas;
    if (ventas == null) {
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
    if (ventas.isEmpty) return _buildVacio();

    return SliverPadding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      sliver: SliverList.builder(
        itemCount: ventas.length + (_hayMas ? 1 : 0),
        itemBuilder: (context, i) {
          if (i == ventas.length) return _buildMas(context);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: VentaCard(
              ventas[i],
              conCliente: !_esCliente,
              onTap: () => _abrir(ventas[i]),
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

  Widget _buildVacio() {
    final conFechas = _fechas != null;
    final cosa = _esCliente ? 'compra' : 'venta';
    return SliverFillRemaining(
      hasScrollBody: false,
      child: CatalogoMensaje(
        icono: Icons.receipt_long_outlined,
        titulo: conFechas ? 'Sin ${cosa}s en estas fechas' : 'Sin resultados',
        detalle: conFechas ? null : 'Ninguna $cosa cumple lo que buscas',
        accion: conFechas ? 'Ver todas las fechas' : 'Quitar filtros',
        onAccion: () => _filtrar(() {
          if (conFechas) {
            _elegidas = (rango: null);
            return;
          }
          _busqueda.clear();
          _pago = null;
          _etapa = null;
          _quien = (preventista: null, creador: null);
        }),
      ),
    );
  }
}
