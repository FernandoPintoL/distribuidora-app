import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import '../services/print_service.dart';
import '../widgets/widgets.dart';
import 'chofer/widgets/prestamo_campos.dart' show diaServidor;
import 'chofer/widgets/prestamo_piezas.dart' show avisarPrestamo;
import 'cliente/widgets/home/filtro_chip.dart';
import 'cliente/widgets/home/home_estilo.dart';
import 'products/widgets/catalogo_grilla.dart';
import 'reportes/widgets/reporte_ventas_piezas.dart';
import 'visitas/widgets/orden_hojas.dart';
import 'visitas/widgets/orden_piezas.dart';

enum _Vista { productos, ventas, sinEntregar }

/// Productos vendidos entre dos fechas.
class ReporteVentasScreen extends StatefulWidget {
  const ReporteVentasScreen({super.key});

  @override
  State<ReporteVentasScreen> createState() => _ReporteVentasScreenState();
}

class _ReporteVentasScreenState extends State<ReporteVentasScreen> {
  final _busqueda = TextEditingController();
  _Vista _vista = _Vista.productos;
  late DateTimeRange _fechas = _rapidas.first.$2;

  /// null = todos. Hasta que llega el primer reporte no se sabe: el servidor
  /// decide con cuál se abre, igual que en la web.
  int? _preventista;
  bool _preventistaDefinido = false;

  ReporteVentas? _reporte;
  String? _error;
  bool _bajandoPdf = false;

  /// Se conservan entre un reporte y otro, para que el filtro no desaparezca.
  List<({int id, String nombre})> _preventistas = const [];

  /// Para descartar una respuesta vieja si ya se cambiaron los filtros.
  int _pedido = 0;

  /// Los períodos más usados; el primero es con el que se abre.
  static List<(String, DateTimeRange)> get _rapidas {
    final hoy = DateUtils.dateOnly(DateTime.now());
    DateTimeRange desde(DateTime inicio, [DateTime? fin]) =>
        DateTimeRange(start: inicio, end: fin ?? hoy);
    final ayer = DateUtils.addDaysToDate(hoy, -1);
    return [
      ('Este mes', desde(DateTime(hoy.year, hoy.month))),
      ('Hoy', desde(hoy)),
      ('Ayer', desde(ayer, ayer)),
      ('Últimos 7 días', desde(DateUtils.addDaysToDate(hoy, -6))),
      (
        'Mes pasado',
        desde(
          DateTime(hoy.year, hoy.month - 1),
          DateTime(hoy.year, hoy.month, 0),
        ),
      ),
    ];
  }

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
    final respuesta = await context
        .read<ReporteVentasProvider>()
        .obtenerReporte(
          desde: _fechas.start,
          hasta: _fechas.end,
          preventistaId: _preventista,
          todos: _preventistaDefinido && _preventista == null,
        );
    if (!mounted || pedido != _pedido) return;
    final reporte = respuesta.success ? respuesta.data : null;
    if (reporte == null && _reporte != null) {
      // Se conserva lo que ya está en pantalla
      avisarPrestamo(
        context,
        'No se pudo actualizar. ${respuesta.message}',
        error: true,
      );
      return;
    }
    setState(() {
      _error = reporte == null ? respuesta.message : null;
      _reporte = reporte;
      if (reporte != null) {
        _preventistas = reporte.preventistas;
        _preventista = reporte.preventistaId;
        _preventistaDefinido = true;
      }
    });
  }

  /// Aplica un filtro y pide el reporte de nuevo.
  void _filtrar(VoidCallback cambio) {
    setState(() {
      cambio();
      _reporte = null;
      _error = null;
    });
    _cargar();
  }

  Future<void> _elegirFechas() async {
    final hoy = DateUtils.dateOnly(DateTime.now());
    final fechas = await showDateRangePicker(
      context: context,
      initialDateRange: _fechas,
      firstDate: DateTime(2020),
      lastDate: hoy,
    );
    if (fechas != null && mounted) _filtrar(() => _fechas = fechas);
  }

  Future<void> _elegirPreventista() async {
    final elegido = await elegirOpcion<int?>(
      context,
      titulo: 'Preventista',
      opciones: [
        ('Todos', null),
        for (final p in _preventistas) (p.nombre, p.id),
      ],
      elegida: _preventista,
    );
    if (elegido != null && mounted) {
      _filtrar(() => _preventista = elegido.valor);
    }
  }

  Future<void> _bajarPdf() async {
    final fechas = _fechas;
    final nombre =
        'reporte-ventas-${diaServidor(fechas.start)}'
        '-al-${diaServidor(fechas.end)}.pdf';
    setState(() => _bajandoPdf = true);
    final pdf = await context.read<ReporteVentasProvider>().descargarPdf(
      desde: fechas.start,
      hasta: fechas.end,
      preventistaId: _preventista,
      todos: _preventista == null,
    );
    final abierto =
        pdf != null &&
        await PrintService().abrirPdfDesdeBytes(
          pdfBytes: pdf,
          nombreArchivo: nombre,
        );
    if (!mounted) return;
    setState(() => _bajandoPdf = false);
    if (!abierto) {
      avisarPrestamo(
        context,
        'No se pudo generar el PDF. Si son muchos días, prueba con menos',
        error: true,
      );
    }
  }

  void _abrirVenta(int id) =>
      Navigator.pushNamed(context, '/venta-detalle', arguments: id);

  @override
  Widget build(BuildContext context) {
    final reporte = _reporte;
    final hayPdf = reporte != null && reporte.ventas.isNotEmpty;

    return Scaffold(
      appBar: CustomGradientAppBar(
        title: 'Reporte de ventas',
        actions: [
          if (_bajandoPdf)
            const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
              ),
            )
          else if (hayPdf)
            IconButton(
              onPressed: _bajarPdf,
              tooltip: 'Descargar PDF',
              icon: const Icon(Icons.picture_as_pdf_outlined),
            ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          _buildFiltros(),
          Expanded(child: _buildContenido(context)),
        ],
      ),
    );
  }

  Widget _buildFiltros() {
    final rapidas = _rapidas;
    // El primer día del mes, "Hoy" y "Este mes" son lo mismo
    final elegida = rapidas.indexWhere((r) => r.$2 == _fechas);
    final DateTimeRange(:start, :end) = _fechas;
    final preventista = _preventistas
        .where((p) => p.id == _preventista)
        .firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(left: 16, right: 8),
          child: Row(
            children: [
              for (final (i, (nombre, fechas)) in rapidas.indexed)
                FiltroChip(
                  nombre: nombre,
                  activo: i == elegida,
                  onTap: () => _filtrar(() => _fechas = fechas),
                ),
              FiltroChip(
                nombre: 'Otras fechas',
                activo: elegida < 0,
                icono: Icons.expand_more,
                onTap: _elegirFechas,
              ),
            ],
          ),
        ),
        if (_preventistas.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: FiltroChip(
                nombre: preventista?.nombre ?? 'Todos los preventistas',
                activo: preventista != null,
                icono: Icons.expand_more,
                onTap: _elegirPreventista,
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: Text(
            start == end
                ? diaRelativo(start)
                : 'Del ${_dia(start)} al ${_dia(end)}',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  static String _dia(DateTime fecha) =>
      '${diaMes(fecha)}'
      '${fecha.year == DateTime.now().year ? '' : ' de ${fecha.year}'}';

  Widget _buildContenido(BuildContext context) {
    final acento = HomeEstilo.acento(context);
    if (_error != null) {
      return CatalogoMensaje(
        icono: Icons.cloud_off_outlined,
        titulo: 'No se pudo cargar el reporte',
        detalle: _error,
        accion: 'Reintentar',
        onAccion: () => _filtrar(() {}),
      );
    }
    final reporte = _reporte;
    if (reporte == null) {
      return Center(child: CircularProgressIndicator(color: acento));
    }
    if (reporte.ventas.isEmpty && reporte.sinEntregar.isEmpty) {
      final puedeVerTodos = _preventistas.isNotEmpty && _preventista != null;
      return CatalogoMensaje(
        icono: Icons.bar_chart,
        titulo: 'Sin ventas en estas fechas',
        detalle: 'Cuentan las ventas aprobadas que tienen preventista',
        accion: puedeVerTodos
            ? 'Ver todos los preventistas'
            : 'Elegir otras fechas',
        onAccion: puedeVerTodos
            ? () => _filtrar(() => _preventista = null)
            : _elegirFechas,
      );
    }

    final filas = _filas(reporte);
    return RefreshIndicator(
      onRefresh: _cargar,
      color: acento,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            sliver: SliverList.list(
              children: [
                ReporteResumen(reporte),
                const SizedBox(height: 12),
                _buildVistas(context, reporte),
                const SizedBox(height: 12),
                if (_vista == _Vista.sinEntregar &&
                    reporte.sinEntregar.isNotEmpty) ...[
                  ReporteSinEntregarAviso(reporte),
                  const SizedBox(height: 12),
                ],
                _buildBusqueda(),
              ],
            ),
          ),
          if (filas.isEmpty)
            SliverPadding(
              padding: const EdgeInsets.all(24),
              sliver: SliverToBoxAdapter(
                child: Text(
                  _busqueda.text.trim().isEmpty
                      ? 'Nada en estas fechas'
                      : 'Ningún resultado para "${_busqueda.text.trim()}"',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    color: HomeEstilo.textoSuave(context),
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              sliver: SliverList.builder(
                itemCount: filas.length,
                itemBuilder: (_, i) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: filas[i](),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Las tarjetas de la vista elegida que cumplen la búsqueda. Cada una se
  /// construye recién al mostrarse.
  List<Widget Function()> _filas(ReporteVentas reporte) {
    final texto = _busqueda.text.trim().toLowerCase();
    bool cumple(List<String?> campos) =>
        campos.any((campo) => (campo ?? '').toLowerCase().contains(texto));
    final conPreventista = _preventistas.isNotEmpty && _preventista == null;

    return switch (_vista) {
      _Vista.productos => [
        for (final p in reporte.productos)
          if (cumple([p.nombre, p.codigo]))
            () => ReporteProductoCard(p, totalUnidades: reporte.unidades),
      ],
      _Vista.ventas => [
        for (final v in reporte.ventas)
          if (cumple([v.cliente, v.numero]))
            () => ReporteVentaCard.vendida(
              v,
              conPreventista: conPreventista,
              onTap: () => _abrirVenta(v.id),
            ),
      ],
      _Vista.sinEntregar => [
        for (final v in reporte.sinEntregar)
          if (cumple([v.cliente, v.numero]))
            () => ReporteVentaCard.sinEntregar(
              v,
              conPreventista: conPreventista,
              onTap: () => _abrirVenta(v.id),
            ),
      ],
    };
  }

  Widget _buildVistas(BuildContext context, ReporteVentas reporte) =>
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final (vista, nombre, cantidad) in [
              (_Vista.productos, 'Productos', reporte.productos.length),
              (_Vista.ventas, 'Ventas', reporte.ventas.length),
              (_Vista.sinEntregar, 'Sin entregar', reporte.sinEntregar.length),
            ])
              FiltroChip(
                nombre: nombre,
                cantidad: '$cantidad',
                activo: _vista == vista,
                onTap: () => setState(() {
                  _vista = vista;
                  _busqueda.clear();
                }),
              ),
          ],
        ),
      );

  Widget _buildBusqueda() => TextField(
    controller: _busqueda,
    textInputAction: TextInputAction.search,
    onChanged: (_) => setState(() {}),
    decoration: InputDecoration(
      hintText: _vista == _Vista.productos
          ? 'Buscar producto o código'
          : 'Buscar cliente o número',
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
}
