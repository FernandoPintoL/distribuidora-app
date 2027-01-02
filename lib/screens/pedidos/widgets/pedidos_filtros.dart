import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../config/app_colors.dart';
import '../../../models/etapa_pedido.dart';
import '../../../providers/providers.dart';
import '../../../services/estados_helpers.dart';
import '../../../services/pedido_service.dart';
import '../../cliente/widgets/home/filtro_chip.dart';
import '../../cliente/widgets/home/home_estilo.dart';
import '../../visitas/widgets/orden_hojas.dart';
import '../helpers/formatters.dart';
import 'pedido_estado_etiqueta.dart';
import 'resumen_piezas.dart';

/// Fechas por las que se filtran los pedidos. null = cualquiera.
class PedidosFechas {
  final DateTimeRange? entrega;
  final DateTimeRange? creacion;
  final DateTimeRange? vencimiento;

  const PedidosFechas({this.entrega, this.creacion, this.vencimiento});

  bool get hay => entrega != null || creacion != null || vencimiento != null;

  @override
  bool operator ==(Object other) =>
      other is PedidosFechas &&
      other.entrega == entrega &&
      other.creacion == creacion &&
      other.vencimiento == vencimiento;

  @override
  int get hashCode => Object.hash(entrega, creacion, vencimiento);

  static DateTimeRange? _rango(DateTime? desde, DateTime? hasta) =>
      desde == null || hasta == null
      ? null
      : DateTimeRange(start: desde, end: hasta);

  /// Las que se usaron para la lista que está en pantalla.
  factory PedidosFechas.de(PedidoProvider p) => PedidosFechas(
    entrega: _rango(
      p.filtroFechaEntregaSolicitadaDesde,
      p.filtroFechaEntregaSolicitadaHasta,
    ),
    creacion: _rango(p.filtroFechaDesde, p.filtroFechaHasta),
    vencimiento: _rango(
      p.filtroFechaVencimientoDesde,
      p.filtroFechaVencimientoHasta,
    ),
  );

  static DateTime hoy([int dias = 0]) {
    final ahora = DateTime.now();
    return DateTime(ahora.year, ahora.month, ahora.day + dias);
  }

  static DateTimeRange dias(int desde, int hasta) =>
      DateTimeRange(start: hoy(desde), end: hoy(hasta));
}

/// Preventista y creador elegidos. null = cualquiera.
typedef PedidosPersonas = ({int? preventista, int? creador});

/// Píldoras para elegir el preventista y quién creó el pedido o la venta.
class PersonasFiltro extends StatelessWidget {
  final PedidosPersonas elegidas;

  /// Las ya cargadas, para mostrar los nombres elegidos.
  final PersonasParaFiltrar? personas;

  /// Trae las personas al abrir una lista. null si no se pudo.
  final Future<PersonasParaFiltrar?> Function() cargar;

  /// Ofrece "El propio cliente" como creador (solo en pedidos).
  final bool conCliente;
  final ValueChanged<PedidosPersonas> onCambio;

  const PersonasFiltro({
    super.key,
    required this.elegidas,
    required this.personas,
    required this.cargar,
    required this.onCambio,
    this.conCliente = false,
  });

  static const _cliente = PedidoService.creadorCliente;

  static String? _nombre(List<PersonaFiltro>? lista, int? id) {
    for (final persona in lista ?? const <PersonaFiltro>[]) {
      if (persona.id == id) return persona.nombre;
    }
    return null;
  }

  Future<void> _elegir(
    BuildContext context, {
    required bool preventista,
  }) async {
    final personas = await cargar();
    if (!context.mounted) return;
    if (personas == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('No se pudo cargar la lista')),
        );
      return;
    }
    final actual = preventista ? elegidas.preventista : elegidas.creador;
    final opcion = await elegirOpcion<int?>(
      context,
      titulo: preventista ? 'Preventista' : 'Creado por',
      elegida: actual,
      opciones: [
        (preventista ? 'Todos' : 'Cualquiera', null),
        if (!preventista && conCliente) ('El propio cliente', _cliente),
        for (final persona
            in preventista ? personas.preventistas : personas.creadores)
          (persona.nombre, persona.id),
      ],
    );
    if (opcion == null || opcion.valor == actual) return;
    onCambio(
      preventista
          ? (preventista: opcion.valor, creador: elegidas.creador)
          : (preventista: elegidas.preventista, creador: opcion.valor),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (:preventista, :creador) = elegidas;
    final nombrePreventista = _nombre(personas?.preventistas, preventista);
    final nombreCreador = conCliente && creador == _cliente
        ? 'el cliente'
        : _nombre(personas?.creadores, creador);

    // En dos líneas si no entran: las dos tienen que verse
    return Wrap(
      runSpacing: 6,
      children: [
        FiltroChip(
          nombre: preventista == null
              ? 'Preventista'
              : 'Preventista: ${nombrePreventista ?? '…'}',
          activo: preventista != null,
          icono: Icons.expand_more,
          onTap: () => _elegir(context, preventista: true),
        ),
        FiltroChip(
          nombre: creador == null
              ? 'Creado por'
              : 'Creado por: ${nombreCreador ?? '…'}',
          activo: creador != null,
          icono: Icons.expand_more,
          onTap: () => _elegir(context, preventista: false),
        ),
      ],
    );
  }
}

/// [PersonasFiltro] de la lista de pedidos.
class PedidosPersonasFiltro extends StatelessWidget {
  final PedidosPersonas elegidas;
  final ValueChanged<PedidosPersonas> onCambio;

  const PedidosPersonasFiltro({
    super.key,
    required this.elegidas,
    required this.onCambio,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PedidoProvider>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 6),
      child: PersonasFiltro(
        elegidas: elegidas,
        personas: (
          preventistas: provider.preventistasFiltro,
          creadores: provider.creadoresFiltro,
        ),
        cargar: provider.cargarPersonasFiltro,
        conCliente: true,
        onCambio: onCambio,
      ),
    );
  }
}

/// Estados en una fila, con su color y cuántos pedidos tiene cada uno.
class PedidosEstados extends StatelessWidget {
  final String? elegido;

  /// Los totales cuentan todos los pedidos: con otro filtro puesto no
  /// coinciden con la lista.
  final bool conTotales;

  /// El cliente filtra por las etapas del recorrido, no por estados internos.
  final bool paraCliente;
  final ValueChanged<String?> onElegir;

  const PedidosEstados({
    super.key,
    required this.elegido,
    required this.conTotales,
    this.paraCliente = false,
    required this.onElegir,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EstadosProvider>();
    final total = conTotales ? provider.stats?.total : null;
    final porEtapa = conTotales ? provider.stats?.porEtapa : null;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
      child: Row(
        children: [
          _chip('Todos', null, total),
          _chip(
            'Atrasados',
            EtapaPedido.atrasados,
            conTotales ? provider.stats?.atrasados : null,
            color: PedidoEstadoEtiqueta.color('#EA580C'),
          ),
          if (paraCliente)
            for (final etapa in EtapaPedido.values)
              _chip(
                etapa.nombre,
                etapa.codigo,
                porEtapa?[etapa.codigo],
                color: PedidoEstadoEtiqueta.color(etapa.color),
              )
          else
            for (final estado in EstadosHelper.getEstadosActivos('proforma'))
              _chip(
                estado.nombre,
                estado.codigo,
                total == null
                    ? null
                    : provider.getContadorEstado(estado.codigo),
                color: PedidoEstadoEtiqueta.color(estado.color),
              ),
        ],
      ),
    );
  }

  Widget _chip(String nombre, String? codigo, int? cantidad, {Color? color}) =>
      FiltroChip(
        nombre: nombre,
        activo: elegido == codigo,
        onTap: () => onElegir(codigo),
        color: color,
        cantidad: cantidad?.toString(),
      );
}

/// Fechas elegidas, cada una con su botón para quitarla.
class PedidosFechasActivas extends StatelessWidget {
  final PedidosFechas fechas;
  final ValueChanged<PedidosFechas> onCambio;

  const PedidosFechasActivas({
    super.key,
    required this.fechas,
    required this.onCambio,
  });

  @override
  Widget build(BuildContext context) {
    final PedidosFechas(:entrega, :creacion, :vencimiento) = fechas;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        spacing: 8,
        children: [
          if (entrega != null)
            _chip(
              context,
              'Entrega: ${PedidosFormatters.rango(entrega)}',
              PedidosFechas(creacion: creacion, vencimiento: vencimiento),
            ),
          if (creacion != null)
            _chip(
              context,
              'Hechos: ${PedidosFormatters.rango(creacion)}',
              PedidosFechas(entrega: entrega, vencimiento: vencimiento),
            ),
          if (vencimiento != null)
            _chip(
              context,
              'Vencen: ${PedidosFormatters.rango(vencimiento)}',
              PedidosFechas(entrega: entrega, creacion: creacion),
            ),
        ],
      ),
    );
  }

  Widget _chip(BuildContext context, String texto, PedidosFechas sin) {
    final acento = HomeEstilo.acento(context);
    return InputChip(
      label: Text(
        texto,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: acento,
        ),
      ),
      backgroundColor: acento.withValues(alpha: 0.1),
      side: BorderSide.none,
      shape: const StadiumBorder(),
      deleteIcon: Icon(Icons.close, size: 18, color: acento),
      deleteButtonTooltipMessage: 'Quitar filtro',
      onPressed: () => onCambio(sin),
      onDeleted: () => onCambio(sin),
    );
  }
}

/// Abre los filtros por fecha. Devuelve null si se cierra sin aplicar.
Future<PedidosFechas?> elegirFechasPedidos(
  BuildContext context,
  PedidosFechas actuales,
) => showModalBottomSheet<PedidosFechas>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Theme.of(context).scaffoldBackgroundColor,
  builder: (_) => _FechasHoja(actuales),
);

class _FechasHoja extends StatefulWidget {
  final PedidosFechas actuales;

  const _FechasHoja(this.actuales);

  @override
  State<_FechasHoja> createState() => _FechasHojaState();
}

class _FechasHojaState extends State<_FechasHoja> {
  late DateTimeRange? _entrega = widget.actuales.entrega;
  late DateTimeRange? _creacion = widget.actuales.creacion;
  late DateTimeRange? _vencimiento = widget.actuales.vencimiento;

  Future<void> _elegir(
    DateTimeRange? actual,
    ValueChanged<DateTimeRange?> guardar,
  ) async {
    final hoy = PedidosFechas.hoy();
    final elegido = await showDateRangePicker(
      context: context,
      initialDateRange: actual,
      firstDate: DateTime(2020),
      lastDate: DateTime(hoy.year + 2, 12, 31),
    );
    if (elegido != null && mounted) setState(() => guardar(elegido));
  }

  @override
  Widget build(BuildContext context) {
    final ayer = PedidosFechas.dias(-1, -1);
    final hoy = PedidosFechas.dias(0, 0);
    final manana = PedidosFechas.dias(1, 1);
    final ultimos = PedidosFechas.dias(-7, 0);
    final proximos = PedidosFechas.dias(0, 7);
    const forma = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(10)),
    );

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Filtrar por fecha',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  tooltip: 'Cerrar',
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            _grupo('Fecha de entrega', _entrega, (r) => _entrega = r, {
              'Ayer': ayer,
              'Hoy': hoy,
              'Mañana': manana,
              'Últimos 7 días': ultimos,
            }),
            _grupo('Fecha del pedido', _creacion, (r) => _creacion = r, {
              'Ayer': ayer,
              'Hoy': hoy,
              'Últimos 7 días': ultimos,
            }),
            _grupo('Vencimiento', _vencimiento, (r) => _vencimiento = r, {
              'Hoy': hoy,
              'Mañana': manana,
              'Próximos 7 días': proximos,
            }),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () =>
                        Navigator.pop(context, const PedidosFechas()),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      foregroundColor: HomeEstilo.acento(context),
                      side: BorderSide(color: HomeEstilo.borde(context)),
                      shape: forma,
                    ),
                    child: const Text('Limpiar'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(
                      context,
                      PedidosFechas(
                        entrega: _entrega,
                        creacion: _creacion,
                        vencimiento: _vencimiento,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      backgroundColor: AppColors.secondaryLight,
                      foregroundColor: AppColors.primaryDark,
                      shape: forma,
                    ),
                    child: const Text(
                      'Ver pedidos',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _grupo(
    String titulo,
    DateTimeRange? elegido,
    ValueChanged<DateTimeRange?> guardar,
    Map<String, DateTimeRange> opciones,
  ) {
    final otro = elegido != null && !opciones.containsValue(elegido);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ResumenTitulo(titulo, arriba: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final MapEntry(key: nombre, value: rango) in opciones.entries)
              ResumenOpcion(
                titulo: nombre,
                elegido: rango == elegido,
                // Tocar la elegida la quita
                onTap: () =>
                    setState(() => guardar(rango == elegido ? null : rango)),
              ),
            ResumenOpcion(
              icono: Icons.calendar_month_outlined,
              titulo: otro ? PedidosFormatters.rango(elegido) : 'Elegir fechas',
              elegido: otro,
              onTap: () => _elegir(elegido, guardar),
            ),
          ],
        ),
      ],
    );
  }
}
