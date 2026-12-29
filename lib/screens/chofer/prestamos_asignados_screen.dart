import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_colors.dart';
import '../../models/prestamo_ubicacion.dart';
import '../../providers/prestamos_provider.dart';
import '../../widgets/widgets.dart';
import '../cliente/widgets/home/filtro_chip.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../pedidos/widgets/pedido_estado_etiqueta.dart';
import '../pedidos/widgets/pedido_piezas.dart';
import '../perfil/widgets/perfil_opciones.dart';
import '../products/widgets/catalogo_grilla.dart';
import 'crear_prestamo_cliente_screen.dart';
import 'crear_prestamo_evento_screen.dart';
import 'prestamo_detalle_screen.dart';
import 'widgets/prestamo_piezas.dart';
import 'widgets/prestamo_vista.dart';

enum _Filtro {
  todos('Todos', null),
  activos('Activos', Color(0xFF503CBD)),
  terminados('Terminados', Color(0xFF16A34A)),
  cancelados('Cancelados', Color(0xFFDC2626));

  final String nombre;
  final Color? color;
  const _Filtro(this.nombre, this.color);

  bool incluye(PrestamoVista prestamo) => switch (this) {
    todos => true,
    activos => prestamo.activo,
    terminados => prestamo.terminado,
    cancelados => prestamo.cancelado,
  };
}

/// Los préstamos del chofer: a clientes, a eventos y de proveedores.
class PrestamosAsignadosScreen extends StatefulWidget {
  final bool showAppBar;

  const PrestamosAsignadosScreen({super.key, this.showAppBar = false});

  @override
  State<PrestamosAsignadosScreen> createState() =>
      _PrestamosAsignadosScreenState();
}

class _PrestamosAsignadosScreenState extends State<PrestamosAsignadosScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _cargar();
    });
  }

  /// Con 0 el servidor usa al usuario de la sesión.
  Future<void> _cargar() =>
      context.read<PrestamosProvider>().cargarPrestamosDelChofer(0);

  Future<void> _nuevo() async {
    final pantalla = await showModalBottomSheet<Widget>(
      context: context,
      isScrollControlled: true,
      builder: (hoja) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Nuevo préstamo',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              PerfilOpciones([
                PerfilOpcion(
                  icono: Icons.person_outline,
                  color: const Color(0xFF2563EB),
                  titulo: 'A un cliente',
                  detalle: 'Canastillas y embases, con o sin una venta',
                  onTap: () =>
                      Navigator.pop(hoja, const CrearPrestamoClienteScreen()),
                ),
                PerfilOpcion(
                  icono: Icons.event_outlined,
                  color: const Color(0xFF9333EA),
                  titulo: 'A un evento',
                  detalle: 'Con encargado, lugar y una o más ventas',
                  onTap: () =>
                      Navigator.pop(hoja, const CrearPrestamoEventoScreen()),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
    if (pantalla == null || !mounted) return;
    final creado = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => pantalla),
    );
    if (creado == true && mounted) _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final acento = HomeEstilo.acento(context);
    final prestamos = context.watch<PrestamosProvider>();

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: widget.showAppBar
            ? const CustomGradientAppBar(title: 'Préstamos')
            : null,
        body: Column(
          children: [
            Material(
              color: Theme.of(context).cardColor,
              child: TabBar(
                labelColor: acento,
                unselectedLabelColor: HomeEstilo.textoSuave(context),
                indicatorColor: acento,
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: HomeEstilo.borde(context),
                labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                tabs: [
                  for (final (nombre, tipo, cantidad) in [
                    ('Clientes', 'cliente', prestamos.prestamosClientes.length),
                    ('Eventos', 'evento', prestamos.prestamosEventos.length),
                    (
                      'Proveedores',
                      'proveedor',
                      prestamos.prestamosProveedores.length,
                    ),
                  ])
                    Tab(
                      height: 64,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(iconoPrestamo(tipo), size: 22),
                            const SizedBox(height: 2),
                            Text(
                              '$nombre ($cantidad)',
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
            Expanded(
              child: TabBarView(
                children: [
                  for (final tipo in const ['cliente', 'evento', 'proveedor'])
                    _Lista(tipo, key: ValueKey(tipo), onCargar: _cargar),
                ],
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _nuevo,
          backgroundColor: AppColors.secondaryLight,
          foregroundColor: AppColors.primaryDark,
          icon: const Icon(Icons.add),
          label: const Text(
            'Nuevo préstamo',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}

/// Los préstamos de un tipo, con búsqueda y filtro por estado.
class _Lista extends StatefulWidget {
  final String tipo;
  final Future<void> Function() onCargar;

  const _Lista(this.tipo, {super.key, required this.onCargar});

  @override
  State<_Lista> createState() => _ListaState();
}

class _ListaState extends State<_Lista> with AutomaticKeepAliveClientMixin {
  final _busqueda = TextEditingController();
  _Filtro _filtro = _Filtro.todos;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  Future<void> _abrir(dynamic prestamo) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            PrestamoDetalleScreen(prestamo: prestamo, tipo: widget.tipo),
      ),
    );
    if (mounted) widget.onCargar();
  }

  Future<void> _anular(PrestamoVista prestamo) async {
    final razon = await showDialog<String>(
      context: context,
      builder: (_) => _AnularDialogo(prestamo),
    );
    if (razon == null || !mounted) return;

    final prestamos = context.read<PrestamosProvider>();
    final motivo = razon.isEmpty ? null : razon;
    final anulado = await switch (widget.tipo) {
      'evento' => prestamos.anularPrestamoEvento(
        prestamo.id,
        razonAnulacion: motivo,
      ),
      'proveedor' => prestamos.anularPrestamoProveedor(
        prestamo.id,
        razonAnulacion: motivo,
      ),
      _ => prestamos.anularPrestamoCliente(prestamo.id, razonAnulacion: motivo),
    };
    if (!mounted) return;
    avisarPrestamo(
      context,
      anulado
          ? 'Préstamo #${prestamo.id} anulado'
          : prestamos.error ?? 'No se pudo anular el préstamo',
      error: !anulado,
    );
    if (anulado) widget.onCargar();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.watch<PrestamosProvider>();
    final (List<dynamic> todos, cargando) = switch (widget.tipo) {
      'evento' => (provider.prestamosEventos, provider.loadingEventos),
      'proveedor' => (
        provider.prestamosProveedores,
        provider.loadingProveedores,
      ),
      _ => (provider.prestamosClientes, provider.loadingClientes),
    };

    if (todos.isEmpty) {
      if (cargando) return const Center(child: CircularProgressIndicator());
      final error = provider.errorCarga;
      return CatalogoMensaje(
        icono: error == null
            ? iconoPrestamo(widget.tipo)
            : Icons.cloud_off_outlined,
        titulo: error == null
            ? 'No hay préstamos'
            : 'No se pudieron cargar los préstamos',
        detalle: error,
        accion: error == null ? 'Actualizar' : 'Reintentar',
        onAccion: widget.onCargar,
      );
    }

    final texto = _busqueda.text.trim().toLowerCase();
    final vistas = [
      for (final prestamo in todos)
        (prestamo, PrestamoVista(prestamo, widget.tipo)),
    ];
    final visibles = vistas
        .where(
          (v) =>
              _filtro.incluye(v.$2) &&
              (texto.isEmpty ||
                  v.$2.nombre.toLowerCase().contains(texto) ||
                  v.$2.referencia.toLowerCase().contains(texto) ||
                  '${v.$2.id}' == texto.replaceFirst('#', '')),
        )
        .toList();

    return RefreshIndicator(
      onRefresh: widget.onCargar,
      color: HomeEstilo.acento(context),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        // Deja libre el botón de nuevo préstamo
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        itemCount: visibles.length + 1,
        itemBuilder: (context, i) => i == 0
            ? _buildFiltros(
                vistas.map((v) => v.$2).toList(),
                hay: visibles.isNotEmpty,
              )
            : Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _Tarjeta(
                  visibles[i - 1].$2,
                  onTap: () => _abrir(visibles[i - 1].$1),
                  onAnular: () => _anular(visibles[i - 1].$2),
                ),
              ),
      ),
    );
  }

  Widget _buildFiltros(List<PrestamoVista> prestamos, {required bool hay}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _busqueda,
          textInputAction: TextInputAction.search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Buscar por nombre, folio o referencia',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _busqueda.text.isEmpty
                ? null
                : IconButton(
                    onPressed: () => setState(_busqueda.clear),
                    tooltip: 'Borrar',
                    icon: const Icon(Icons.close),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: [
              for (final filtro in _Filtro.values)
                FiltroChip(
                  nombre: filtro.nombre,
                  color: filtro.color,
                  cantidad: '${prestamos.where(filtro.incluye).length}',
                  activo: filtro == _filtro,
                  onTap: () => setState(() => _filtro = filtro),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (!hay)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              'Ningún préstamo coincide',
              style: TextStyle(
                fontSize: 14,
                color: HomeEstilo.textoSuave(context),
              ),
            ),
          ),
      ],
    );
  }
}

class _Tarjeta extends StatelessWidget {
  final PrestamoVista prestamo;
  final VoidCallback onTap;
  final VoidCallback onAnular;

  const _Tarjeta(this.prestamo, {required this.onTap, required this.onAnular});

  @override
  Widget build(BuildContext context) {
    final p = prestamo;
    final suave = HomeEstilo.textoSuave(context);
    final rojo = PedidoAviso.rojo(context);
    final (estado, color) = p.etiqueta;
    final encargado = p.tipo != 'evento'
        ? null
        : p.datos.where((d) => d.$1 == 'Encargado').firstOrNull?.$2;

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
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PrestamoFoto.de(p),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.nombre,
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
                            Text(
                              'Folio #${p.id}',
                              style: TextStyle(fontSize: 13, color: suave),
                            ),
                            if (p.referencia.isNotEmpty)
                              Text(
                                'Ref. ${p.referencia}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 13, color: suave),
                              ),
                            EstadoEtiqueta(estado, color),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (p.activo)
                    PopupMenuButton<void>(
                      tooltip: 'Más opciones',
                      icon: Icon(Icons.more_vert, color: suave),
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          onTap: onAnular,
                          child: Text(
                            'Anular préstamo',
                            style: TextStyle(color: rojo),
                          ),
                        ),
                      ],
                    )
                  else
                    const SizedBox(width: 8),
                ],
              ),
              const SizedBox(height: 10),
              for (final articulo in p.articulos)
                Padding(
                  padding: const EdgeInsets.only(right: 8, bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          articulo.nombre,
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        !p.activo
                            ? unidades(articulo.prestadas)
                            : articulo.faltan == articulo.prestadas
                            ? 'Faltan ${articulo.faltan}'
                            : articulo.faltan == 0
                            ? 'Devuelto'
                            : 'Faltan ${articulo.faltan} de ${articulo.prestadas}',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: p.activo ? HomeEstilo.acento(context) : suave,
                        ),
                      ),
                    ],
                  ),
                ),
              if (p.activo && p.devolverEl != null)
                PrestamoDato(
                  p.vencido
                      ? Icons.warning_amber_rounded
                      : Icons.event_available_outlined,
                  p.vencido
                      ? 'Debía volver el ${fechaCorta(p.devolverEl)}'
                      : 'Devolver hasta el ${fechaCorta(p.devolverEl)}',
                  color: p.vencido ? rojo : null,
                ),
              if (encargado != null)
                PrestamoDato(Icons.badge_outlined, 'Encargado: $encargado'),
              for (final ubicacion in p.ubicaciones)
                if (_lugar(ubicacion) case final lugar when lugar.isNotEmpty)
                  PrestamoDato(Icons.location_on_outlined, lugar),
            ],
          ),
        ),
      ),
    );
  }

  static String _lugar(PrestamoUbicacion ubicacion) => [
    ubicacion.observaciones ?? '',
    ubicacion.localidad?.nombre ?? '',
  ].where((t) => t.trim().isNotEmpty).join(' · ');
}

/// Confirma la anulación. Devuelve la razón, o null si se arrepiente.
class _AnularDialogo extends StatefulWidget {
  final PrestamoVista prestamo;

  const _AnularDialogo(this.prestamo);

  @override
  State<_AnularDialogo> createState() => _AnularDialogoState();
}

class _AnularDialogoState extends State<_AnularDialogo> {
  final _razon = TextEditingController();

  @override
  void dispose() {
    _razon.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('¿Anular el préstamo #${widget.prestamo.id}?'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${widget.prestamo.nombre}. No se puede deshacer.'),
        const SizedBox(height: 16),
        TextField(
          controller: _razon,
          maxLength: 500,
          minLines: 2,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Motivo (opcional)',
            alignLabelWithHint: true,
            counterText: '',
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        style: TextButton.styleFrom(
          foregroundColor: HomeEstilo.acento(context),
        ),
        child: const Text('Volver'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, _razon.text.trim()),
        style: TextButton.styleFrom(foregroundColor: PedidoAviso.rojo(context)),
        child: const Text('Anular préstamo'),
      ),
    ],
  );
}
