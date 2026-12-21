import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../widgets/widgets.dart';
import '../carrito/carrito_screen.dart';
import '../chofer/marcar_visita_screen.dart';
import '../chofer/mis_visitas_historial_screen.dart';
import '../cliente/widgets/home/filtro_chip.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../pedidos/widgets/pedido_piezas.dart';
import '../products/widgets/catalogo_grilla.dart';
import 'client_location_map_screen.dart';
import 'mapa_orden_del_dia_screen.dart';
import 'widgets/orden_hojas.dart';
import 'widgets/orden_piezas.dart';
import 'widgets/orden_semana.dart';

enum _Vista {
  lista('Lista', Icons.format_list_bulleted),
  horarios('Horarios', Icons.schedule),
  localidades('Localidades', Icons.location_on_outlined),
  semana('Semana', Icons.date_range_outlined);

  final String nombre;
  final IconData icono;

  const _Vista(this.nombre, this.icono);
}

/// Clientes a visitar en un día, según su horario de visita.
class OrdenDelDiaScreen extends StatefulWidget {
  const OrdenDelDiaScreen({super.key});

  @override
  State<OrdenDelDiaScreen> createState() => _OrdenDelDiaScreenState();
}

class _OrdenDelDiaScreenState extends State<OrdenDelDiaScreen> {
  final _busqueda = TextEditingController();
  _Vista _vista = _Vista.lista;
  late DateTime _fecha = _hoy;

  OrdenDelDia? _orden;
  SemanaOrdenDelDia? _semana;
  String? _error;

  /// Para descartar una respuesta vieja si ya se pidió otra fecha.
  int _pedido = 0;

  /// null = todos.
  bool? _visitados;

  /// null = todas.
  String? _localidad;
  RangoHoras _horas = (desde: null, hasta: null);

  static DateTime get _hoy => DateUtils.dateOnly(DateTime.now());

  bool get _enSemana => _vista == _Vista.semana;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    final pedido = ++_pedido;
    final visitas = context.read<VisitaProvider>();
    final respuesta = _enSemana
        ? await visitas.obtenerSemana(_fecha)
        : await visitas.obtenerOrdenDelDia(_fecha);
    if (!mounted || pedido != _pedido) return;

    final datos = respuesta.success ? respuesta.data : null;
    if (datos == null && (_orden != null || _semana != null)) {
      // Se conserva lo que ya está en pantalla
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo actualizar. ${respuesta.message}')),
      );
      return;
    }
    setState(() {
      _error = datos == null ? respuesta.message : null;
      if (datos is SemanaOrdenDelDia) _semana = datos;
      if (datos is OrdenDelDia) {
        _orden = datos;
        // La localidad elegida puede no tener clientes este día
        if (!datos.clientes.any((c) => c.nombreLocalidad == _localidad)) {
          _localidad = null;
        }
      }
    });
  }

  /// Borra lo que hay en pantalla y lo pide de nuevo.
  void _recargar() {
    setState(() {
      _orden = null;
      _semana = null;
      _error = null;
    });
    _cargar();
  }

  void _cambiarVista(_Vista vista) {
    final antes = _enSemana;
    setState(() => _vista = vista);
    // Lista, horarios y localidades muestran los mismos datos
    if (antes != _enSemana) _recargar();
  }

  void _irA(DateTime fecha, {_Vista? vista}) {
    _fecha = DateUtils.dateOnly(fecha);
    _vista = vista ?? _vista;
    _recargar();
  }

  Future<void> _elegirFecha() async {
    final fecha = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: DateTime(2020),
      lastDate: DateTime(_hoy.year + 5, 12, 31),
    );
    if (fecha != null && mounted && fecha != _fecha) _irA(fecha);
  }

  void _quitarFiltros() => setState(() {
    _busqueda.clear();
    _visitados = null;
    _localidad = null;
    _horas = (desde: null, hasta: null);
  });

  /// Con todos los filtros menos el de visitados, que muestra sus cantidades.
  List<ClienteOrdenDelDia> _filtrar(List<ClienteOrdenDelDia> clientes) {
    final texto = _busqueda.text.trim().toLowerCase();
    final (:desde, :hasta) = _horas;
    return clientes.where((c) {
      final hora = horaCorta(c.ventanaHoraria.horaInicio) ?? '';
      return (_localidad == null || c.nombreLocalidad == _localidad) &&
          (c.nombre.toLowerCase().contains(texto) ||
              (c.codigoCliente ?? '').toLowerCase().contains(texto)) &&
          (desde == null || hora.compareTo(desde) >= 0) &&
          (hasta == null || hora.compareTo(hasta) <= 0);
    }).toList();
  }

  Client _cliente(ClienteOrdenDelDia c) => Client(
    id: c.clienteId,
    nombre: c.nombre,
    codigoCliente: c.codigoCliente,
    telefono: c.telefono,
    email: c.email,
    fotoPerfil: c.fotoPerfil,
    activo: true,
  );

  Future<T?> _abrir<T>(Widget pantalla, {String? ruta}) => Navigator.push<T>(
    context,
    MaterialPageRoute(
      settings: RouteSettings(name: ruta),
      builder: (_) => pantalla,
    ),
  );

  Future<void> _marcarVisita(ClienteOrdenDelDia cliente) async {
    final registrada = await _abrir(
      MarcarVisitaScreen(cliente: _cliente(cliente)),
    );
    if (registrada == true && mounted) _cargar();
  }

  void _hacerPedido(ClienteOrdenDelDia cliente) => _abrir(
    CarritoScreen(clientePreseleccionado: _cliente(cliente)),
    // Con este nombre, "Ver carrito" sabe volver a esta pantalla
    ruta: '/carrito',
  );

  void _verMapa(ClienteOrdenDelDia cliente) => _abrir(
    ClientLocationMapScreen(
      clienteName: cliente.nombre,
      latitude: cliente.direccion.latitud!,
      longitude: cliente.direccion.longitud!,
      address: cliente.lugar,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final clientes = _orden?.clientes ?? [];
    return Scaffold(
      appBar: CustomGradientAppBar(
        title: 'Orden del día',
        actions: [
          IconButton(
            onPressed: () => _abrir(const MisVisitasHistorialScreen()),
            tooltip: 'Historial de visitas',
            icon: const Icon(Icons.history),
          ),
          if (clientes.any((c) => c.tieneMapa))
            IconButton(
              onPressed: () =>
                  _abrir(MapaOrdenDelDiaScreen(clientes: clientes)),
              tooltip: 'Ver todos en el mapa',
              icon: const Icon(Icons.map_outlined),
            ),
        ],
      ),
      body: Column(
        children: [
          _buildVistas(context),
          _buildFecha(context),
          Expanded(child: _buildContenido(context)),
        ],
      ),
    );
  }

  Widget _buildVistas(BuildContext context) {
    final acento = HomeEstilo.acento(context);
    return DefaultTabController(
      // Al tocar un día de la semana se pasa a la lista
      key: ValueKey(_enSemana),
      length: _Vista.values.length,
      initialIndex: _vista.index,
      child: Material(
        color: Theme.of(context).cardColor,
        child: TabBar(
          onTap: (i) => _cambiarVista(_Vista.values[i]),
          labelColor: acento,
          unselectedLabelColor: HomeEstilo.textoSuave(context),
          indicatorColor: acento,
          indicatorSize: TabBarIndicatorSize.tab,
          dividerColor: HomeEstilo.borde(context),
          labelPadding: const EdgeInsets.symmetric(horizontal: 4),
          tabs: [
            for (final vista in _Vista.values)
              Tab(
                height: 60,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(vista.icono, size: 22),
                      const SizedBox(height: 2),
                      Text(
                        vista.nombre,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFecha(BuildContext context) {
    final acento = HomeEstilo.acento(context);
    final hoy = _hoy;
    final lunes = DateUtils.addDaysToDate(_fecha, 1 - _fecha.weekday);
    final domingo = DateUtils.addDaysToDate(lunes, 6);
    final actual = _enSemana
        ? !hoy.isBefore(lunes) && !hoy.isAfter(domingo)
        : _fecha == hoy;
    final titulo = _enSemana
        ? 'Del ${diaMes(lunes)} al ${diaMes(domingo)}'
        : '${actual ? 'Hoy, ' : ''}${diaLargo(_fecha)}';

    Widget flecha(IconData icono, String nombre, int sentido) => IconButton(
      onPressed: () =>
          _irA(DateUtils.addDaysToDate(_fecha, sentido * (_enSemana ? 7 : 1))),
      tooltip: nombre,
      icon: Icon(icono, color: acento),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
      child: Row(
        children: [
          flecha(Icons.chevron_left, 'Anterior', -1),
          Expanded(
            child: InkWell(
              onTap: _elegirFecha,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  '${titulo[0].toUpperCase()}${titulo.substring(1)}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          if (!actual)
            TextButton(
              onPressed: () => _irA(hoy),
              style: TextButton.styleFrom(foregroundColor: acento),
              child: const Text('Ir a hoy'),
            ),
          flecha(Icons.chevron_right, 'Siguiente', 1),
        ],
      ),
    );
  }

  Widget _buildContenido(BuildContext context) {
    if (_error != null) {
      return CatalogoMensaje(
        icono: Icons.cloud_off_outlined,
        titulo: 'No se pudo cargar la orden del día',
        detalle: _error,
        accion: 'Reintentar',
        onAccion: _recargar,
      );
    }

    final semana = _semana;
    final orden = _orden;
    if (semana == null && orden == null) {
      return Center(
        child: CircularProgressIndicator(color: HomeEstilo.acento(context)),
      );
    }
    return RefreshIndicator(
      onRefresh: _cargar,
      color: HomeEstilo.acento(context),
      child: semana != null
          ? OrdenSemana(
              semana: semana,
              hoy: _hoy,
              onElegir: (fecha) => _irA(fecha, vista: _Vista.lista),
            )
          : _buildOrden(context, orden!),
    );
  }

  Widget _buildOrden(BuildContext context, OrdenDelDia orden) {
    if (orden.clientes.isEmpty) {
      return CatalogoMensaje(
        icono: Icons.event_available_outlined,
        titulo: 'Sin clientes para visitar',
        detalle: 'Ningún cliente tiene horario de visita este día',
        accion: 'Ver la semana',
        onAccion: () => _cambiarVista(_Vista.semana),
      );
    }

    final filtrados = _filtrar(orden.clientes);
    final visibles = [
      for (final c in filtrados)
        if (_visitados == null || c.visitado == _visitados) c,
    ];
    final filas = _agrupar(visibles);

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          sliver: SliverList.list(
            children: [
              OrdenResumen(orden.resumen),
              if (!orden.puedeRegistrarVisitas) ...[
                const SizedBox(height: 10),
                const PedidoAviso(
                  texto:
                      'Puedes ver la orden y hacer pedidos. Para marcar '
                      'visitas, tu usuario necesita una ficha de empleado.',
                ),
              ],
              const SizedBox(height: 12),
              _buildBusqueda(),
            ],
          ),
        ),
        SliverToBoxAdapter(child: _buildFiltros(orden.clientes, filtrados)),
        if (visibles.isEmpty)
          SliverToBoxAdapter(
            child: CatalogoMensaje(
              icono: Icons.search_off,
              titulo: 'Ningún cliente con estos filtros',
              accion: 'Quitar filtros',
              onAccion: _quitarFiltros,
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            sliver: SliverList.builder(
              itemCount: filas.length,
              itemBuilder: (_, i) => switch (filas[i]) {
                (final String titulo, final List<ClienteOrdenDelDia> suyos) =>
                  OrdenGrupoTitulo(
                    nombre: titulo,
                    hechas: suyos.where((c) => c.visitado).length,
                    total: suyos.length,
                  ),
                final fila => _buildCliente(
                  fila as ClienteOrdenDelDia,
                  orden.puedeRegistrarVisitas,
                ),
              },
            ),
          ),
      ],
    );
  }

  /// Los clientes uno tras otro; si la vista agrupa, con un (título, clientes)
  /// antes de cada grupo.
  List<Object> _agrupar(List<ClienteOrdenDelDia> clientes) {
    if (_vista == _Vista.lista) return clientes;
    final grupos = <String, List<ClienteOrdenDelDia>>{};
    for (final c in clientes) {
      final grupo = _vista == _Vista.horarios
          ? 'De ${c.horario}'
          : c.nombreLocalidad;
      (grupos[grupo] ??= []).add(c);
    }
    return [
      for (final nombre in grupos.keys.toList()..sort()) ...[
        (nombre, grupos[nombre]!),
        ...grupos[nombre]!,
      ],
    ];
  }

  Widget _buildCliente(ClienteOrdenDelDia cliente, bool puedeMarcar) {
    final onVisita = puedeMarcar && !cliente.visitado
        ? () => _marcarVisita(cliente)
        : null;
    final onMapa = cliente.tieneMapa ? () => _verMapa(cliente) : null;
    void onPedido() => _hacerPedido(cliente);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: OrdenClienteCard(
        cliente: cliente,
        onTap: () => verOrdenCliente(
          context,
          cliente,
          onVisita: onVisita,
          onPedido: onPedido,
          onMapa: onMapa,
        ),
        onVisita: onVisita,
        onPedido: onPedido,
        onMapa: onMapa,
      ),
    );
  }

  Widget _buildBusqueda() => TextField(
    controller: _busqueda,
    textInputAction: TextInputAction.search,
    onChanged: (_) => setState(() {}),
    decoration: InputDecoration(
      hintText: 'Buscar por nombre o código',
      prefixIcon: const Icon(Icons.search),
      suffixIcon: _busqueda.text.isEmpty
          ? null
          : IconButton(
              onPressed: () => setState(_busqueda.clear),
              tooltip: 'Borrar',
              icon: const Icon(Icons.close),
            ),
    ),
  );

  Widget _buildFiltros(
    List<ClienteOrdenDelDia> clientes,
    List<ClienteOrdenDelDia> filtrados,
  ) {
    final hechos = filtrados.where((c) => c.visitado).length;
    final (:desde, :hasta) = _horas;
    final horario = desde != null && desde == hasta
        ? 'A las $desde'
        : [
            if (desde != null) 'Desde $desde',
            if (hasta != null) 'Hasta $hasta',
          ].join(' · ');
    final estados = <(String, bool?, Color?, int)>[
      ('Todos', null, null, filtrados.length),
      ('Pendientes', false, const Color(0xFFD97706), filtrados.length - hechos),
      ('Visitados', true, const Color(0xFF16A34A), hechos),
    ];

    Widget fila(List<Widget> chips) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.only(left: 16, right: 8),
      child: Row(children: chips),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        fila([
          for (final (nombre, valor, color, cantidad) in estados)
            FiltroChip(
              nombre: nombre,
              activo: _visitados == valor,
              color: color,
              cantidad: '$cantidad',
              onTap: () => setState(() => _visitados = valor),
            ),
        ]),
        const SizedBox(height: 8),
        fila([
          FiltroChip(
            nombre: _localidad ?? 'Localidad',
            activo: _localidad != null,
            icono: Icons.expand_more,
            onTap: () async {
              final elegida = await elegirLocalidad(
                context,
                clientes,
                _localidad,
              );
              if (elegida == null || !mounted) return;
              setState(() => _localidad = elegida.isEmpty ? null : elegida);
            },
          ),
          FiltroChip(
            nombre: horario.isEmpty ? 'Horario' : horario,
            activo: horario.isNotEmpty,
            icono: Icons.expand_more,
            onTap: () async {
              final rango = await elegirHorario(context, clientes, _horas);
              if (rango != null && mounted) setState(() => _horas = rango);
            },
          ),
        ]),
      ],
    );
  }
}
