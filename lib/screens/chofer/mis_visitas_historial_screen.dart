import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../widgets/widgets.dart';
import '../clients/widgets/cliente_foto.dart';
import '../clients/widgets/visitas_tab_widget.dart' show iconoVisita;
import '../cliente/widgets/home/filtro_chip.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../pedidos/widgets/pedido_estado_etiqueta.dart';
import '../pedidos/widgets/pedido_piezas.dart';
import '../products/widgets/catalogo_grilla.dart';
import '../products/widgets/rangos_precio.dart';
import '../visitas/widgets/orden_hojas.dart';
import '../visitas/widgets/orden_piezas.dart';
import 'visita_detalle_screen.dart';
import 'widgets/prestamo_campos.dart' show diaServidor;
import 'widgets/prestamo_piezas.dart';

/// Visitas registradas, de la más reciente a la más antigua.
class MisVisitasHistorialScreen extends StatefulWidget {
  const MisVisitasHistorialScreen({super.key});

  @override
  State<MisVisitasHistorialScreen> createState() =>
      _MisVisitasHistorialScreenState();
}

class _MisVisitasHistorialScreenState extends State<MisVisitasHistorialScreen> {
  final _scroll = ScrollController();

  /// null = aún no se cargaron.
  List<VisitaPreventistaCliente>? _visitas;
  ResumenVisitas? _resumen;
  String? _error;
  int _pagina = 1;
  bool _hayMas = false;
  bool _cargandoMas = false;

  /// Para descartar una respuesta vieja si ya se cambiaron los filtros.
  int _pedido = 0;

  bool _soloMias = false;
  EstadoVisitaPreventista? _estado;
  TipoVisitaPreventista? _tipo;
  DateTimeRange? _fechas;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 400) _cargarMas();
    });
    _cargar();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  String? get _desde => _fechas == null ? null : diaServidor(_fechas!.start);
  String? get _hasta => _fechas == null ? null : diaServidor(_fechas!.end);

  Future<PaginatedResponse<VisitaPreventistaCliente>> _pedirPagina(
    int pagina,
  ) => context.read<VisitaProvider>().obtenerHistorial(
    pagina: pagina,
    desde: _desde,
    hasta: _hasta,
    estado: _estado,
    tipo: _tipo,
    soloMias: _soloMias,
  );

  Future<void> _cargar() async {
    final pedido = ++_pedido;
    final (lista, resumen) = await (
      _pedirPagina(1),
      context.read<VisitaProvider>().obtenerResumen(
        desde: _desde,
        hasta: _hasta,
        tipo: _tipo,
        soloMias: _soloMias,
      ),
    ).wait;
    if (!mounted || pedido != _pedido) return;

    final datos = lista.success ? lista.data : null;
    if (datos == null && _visitas != null) {
      // Se conserva lo que ya está en pantalla
      avisarPrestamo(
        context,
        'No se pudo actualizar. ${lista.message}',
        error: true,
      );
      return;
    }
    setState(() {
      _error = datos == null ? lista.message : null;
      _visitas = datos?.data;
      _resumen = resumen.success ? resumen.data : null;
      _pagina = 1;
      _hayMas = datos != null && 1 < (datos.lastPage ?? 1);
      _cargandoMas = false;
    });
  }

  Future<void> _cargarMas({bool reintento = false}) async {
    final visitas = _visitas;
    if (visitas == null || !_hayMas || _cargandoMas) return;
    // Si falló, se vuelve a pedir solo con el botón
    if (_error != null && !reintento) return;
    final pedido = _pedido;
    setState(() {
      _cargandoMas = true;
      _error = null;
    });
    final respuesta = await _pedirPagina(_pagina + 1);
    if (!mounted || pedido != _pedido) return;
    final datos = respuesta.success ? respuesta.data : null;
    setState(() {
      _cargandoMas = false;
      if (datos == null) {
        _error = respuesta.message;
        return;
      }
      // Si entre tanto se registró otra, la página trae alguna repetida
      final vistas = {for (final v in visitas) v.id};
      _visitas = [...visitas, ...datos.data.where((v) => vistas.add(v.id))];
      _pagina++;
      _hayMas = _pagina < (datos.lastPage ?? 1);
    });
  }

  /// Aplica un filtro y vuelve a pedir la lista. El resumen viejo se queda
  /// hasta que llegue el nuevo, para que los filtros no salten.
  void _filtrar(VoidCallback cambio) {
    setState(() {
      cambio();
      _visitas = null;
      _error = null;
      _cargandoMas = false;
    });
    _cargar();
  }

  void _quitarFiltros() => _filtrar(() {
    _soloMias = false;
    _estado = null;
    _tipo = null;
    _fechas = null;
  });

  static DateTimeRange _ultimosDias(int dias) {
    final hoy = DateUtils.dateOnly(DateTime.now());
    return DateTimeRange(
      start: DateUtils.addDaysToDate(hoy, 1 - dias),
      end: hoy,
    );
  }

  Future<void> _elegirFechas() async {
    final hoy = DateUtils.dateOnly(DateTime.now());
    final ayer = DateUtils.addDaysToDate(hoy, -1);
    final rapidas = <(String, DateTimeRange?)>[
      ('Cualquier fecha', null),
      ('Hoy', _ultimosDias(1)),
      ('Ayer', DateTimeRange(start: ayer, end: ayer)),
      ('Últimos 7 días', _ultimosDias(7)),
      ('Últimos 30 días', _ultimosDias(30)),
    ];
    // No es una fecha de verdad: abre el calendario
    final otras = DateTimeRange(start: DateTime(1), end: DateTime(1));
    final elegida = await elegirOpcion<DateTimeRange?>(
      context,
      titulo: 'Fecha de la visita',
      opciones: [...rapidas, ('Elegir otras fechas…', otras)],
      elegida: rapidas.any((r) => r.$2 == _fechas) ? _fechas : otras,
    );
    if (elegida == null || !mounted) return;
    var fechas = elegida.valor;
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

  Future<void> _elegirTipo() async {
    final elegido = await elegirOpcion<TipoVisitaPreventista?>(
      context,
      titulo: 'Tipo de visita',
      opciones: [
        ('Todos', null),
        for (final tipo in TipoVisitaPreventista.values) (tipo.label, tipo),
      ],
      elegida: _tipo,
    );
    if (elegido != null && mounted) _filtrar(() => _tipo = elegido.valor);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const CustomGradientAppBar(title: 'Historial de visitas'),
    body: _error != null && _visitas == null
        ? CatalogoMensaje(
            icono: Icons.cloud_off_outlined,
            titulo: 'No se pudieron cargar las visitas',
            detalle: _error,
            accion: 'Reintentar',
            onAccion: () => _filtrar(() {}),
          )
        : RefreshIndicator(
            onRefresh: _cargar,
            color: HomeEstilo.acento(context),
            child: _buildLista(context),
          ),
  );

  Widget _buildLista(BuildContext context) {
    final acento = HomeEstilo.acento(context);
    final visitas = _visitas;
    final resumen = _resumen;
    final hayFiltros =
        _soloMias || _estado != null || _tipo != null || _fechas != null;

    return CustomScrollView(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        if (resumen != null)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            sliver: SliverToBoxAdapter(child: _Resumen(resumen)),
          ),
        SliverPadding(
          padding: const EdgeInsets.only(top: 12),
          sliver: SliverToBoxAdapter(child: _buildFiltros()),
        ),
        if (visitas == null)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator(color: acento)),
            ),
          )
        else if (visitas.isEmpty)
          SliverToBoxAdapter(
            child: hayFiltros
                ? CatalogoMensaje(
                    icono: Icons.search_off,
                    titulo: 'Ninguna visita con estos filtros',
                    accion: 'Quitar filtros',
                    onAccion: _quitarFiltros,
                  )
                : CatalogoMensaje(
                    icono: Icons.assignment_outlined,
                    titulo: 'No hay visitas registradas',
                    accion: 'Actualizar',
                    onAccion: () => _filtrar(() {}),
                  ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            sliver: SliverList.builder(
              itemCount: visitas.length + (_hayMas ? 1 : 0),
              itemBuilder: (context, i) => i == visitas.length
                  ? _buildPie(acento)
                  : _buildVisita(visitas, i),
            ),
          ),
      ],
    );
  }

  Widget _buildPie(Color acento) => Padding(
    padding: const EdgeInsets.all(16),
    child: Center(
      child: _error != null
          ? TextButton(
              onPressed: () => _cargarMas(reintento: true),
              style: TextButton.styleFrom(foregroundColor: acento),
              child: const Text('No se pudieron cargar más. Reintentar'),
            )
          : CircularProgressIndicator(color: acento),
    ),
  );

  /// La visita y, si es la primera de ese día, la fecha arriba.
  Widget _buildVisita(List<VisitaPreventistaCliente> visitas, int i) {
    final visita = visitas[i];
    final fecha = visita.fechaHoraVisita;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (i == 0 ||
            !DateUtils.isSameDay(visitas[i - 1].fechaHoraVisita, fecha))
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 10),
            child: Text(
              diaRelativo(fecha),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
        _Visita(
          visita,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => VisitaDetalleScreen(visita: visita),
            ),
          ),
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _buildFiltros() {
    final resumen = _resumen;
    final fechas = _fechas;
    final estados = <(String, EstadoVisitaPreventista?, Color?, int?)>[
      ('Todas', null, null, resumen?.total),
      (
        'Atendidas',
        EstadoVisitaPreventista.EXITOSA,
        const Color(0xFF16A34A),
        resumen?.atendidas,
      ),
      (
        'No atendidas',
        EstadoVisitaPreventista.NO_ATENDIDO,
        const Color(0xFFDC2626),
        resumen?.noAtendidas,
      ),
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
          for (final (nombre, estado, color, cantidad) in estados)
            FiltroChip(
              nombre: nombre,
              activo: _estado == estado,
              color: color,
              cantidad: cantidad?.toString(),
              onTap: () => _filtrar(() => _estado = estado),
            ),
        ]),
        const SizedBox(height: 8),
        fila([
          if (resumen?.esEmpleado ?? _soloMias)
            FiltroChip(
              nombre: 'Solo mías',
              activo: _soloMias,
              onTap: () => _filtrar(() => _soloMias = !_soloMias),
            ),
          FiltroChip(
            nombre: fechas == null ? 'Fecha' : _textoFechas(fechas),
            activo: fechas != null,
            icono: Icons.expand_more,
            onTap: _elegirFechas,
          ),
          FiltroChip(
            nombre: _tipo?.label ?? 'Tipo',
            activo: _tipo != null,
            icono: Icons.expand_more,
            onTap: _elegirTipo,
          ),
        ]),
      ],
    );
  }

  static String _textoFechas(DateTimeRange fechas) {
    final DateTimeRange(:start, :end) = fechas;
    if (start == end) return diaRelativo(start);
    String corta(DateTime f) => '${f.day}/${f.month}/${f.year}';
    return '${corta(start)} al ${corta(end)}';
  }
}

/// Cuántas visitas hay y cómo fueron.
class _Resumen extends StatelessWidget {
  final ResumenVisitas resumen;

  const _Resumen(this.resumen);

  @override
  Widget build(BuildContext context) {
    final total = resumen.total;
    String de(int cantidad) =>
        '$cantidad (${total == 0 ? 0 : (cantidad * 100 / total).round()}%)';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$total',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: HomeEstilo.acento(context),
                  ),
                ),
                TextSpan(
                  text: total == 1 ? ' visita' : ' visitas',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          PrestamoDato(
            Icons.check_circle_outline,
            'Atendidas: ${de(resumen.atendidas)}',
            color: RangoEnCarrito.verde(context),
          ),
          PrestamoDato(
            Icons.cancel_outlined,
            'No atendidas: ${de(resumen.noAtendidas)}',
            color: PedidoAviso.rojo(context),
          ),
          PrestamoDato(
            Icons.schedule,
            'Fuera de horario: ${de(resumen.fueraHorario)}',
            color: PrestamoCuenta.naranja(context),
          ),
        ],
      ),
    );
  }
}

class _Visita extends StatelessWidget {
  final VisitaPreventistaCliente visita;
  final VoidCallback onTap;

  const _Visita(this.visita, {required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cliente = visita.cliente;
    final observaciones = visita.observaciones?.trim() ?? '';

    return Material(
      color: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(HomeEstilo.radio),
        side: BorderSide(color: HomeEstilo.borde(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (cliente != null) ...[
                ClienteFoto(cliente),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cliente?.nombre ?? 'Cliente eliminado',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        VisitaEstado(visita),
                        Text(
                          horaDe(visita.fechaHoraVisita),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    PrestamoDato(
                      iconoVisita(visita.tipoVisita),
                      visita.tipoVisita.label,
                    ),
                    if (visita.preventistaNombre case final preventista?)
                      PrestamoDato(Icons.badge_outlined, preventista),
                    if (visita.motivoNoAtencion case final motivo?)
                      PrestamoDato(
                        Icons.info_outline,
                        motivo.label,
                        color: PedidoAviso.rojo(context),
                      ),
                    if (!visita.dentroVentanaHoraria)
                      PrestamoDato(
                        Icons.schedule,
                        'Fuera de horario',
                        color: PrestamoCuenta.naranja(context),
                      ),
                    if (observaciones.isNotEmpty)
                      PrestamoDato(Icons.notes, observaciones),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: HomeEstilo.textoSuave(context)),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Atendida" o "No atendida", con su color.
class VisitaEstado extends StatelessWidget {
  final VisitaPreventistaCliente visita;

  const VisitaEstado(this.visita, {super.key});

  @override
  Widget build(BuildContext context) =>
      visita.estadoVisita == EstadoVisitaPreventista.EXITOSA
      ? const EstadoEtiqueta('Atendida', '#16A34A')
      : const EstadoEtiqueta('No atendida', '#DC2626');
}
