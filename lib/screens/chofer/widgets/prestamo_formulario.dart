import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../models/prestable.dart';
import '../../../models/venta.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/ventas_provider.dart';
import '../../../services/api_service.dart';
import '../../../utils/date_picker_utils.dart';
import '../../cliente/widgets/home/home_estilo.dart';
import '../../pedidos/widgets/entrega_piezas.dart';
import '../../pedidos/widgets/pedido_piezas.dart';
import 'prestamo_campos.dart';
import 'prestamo_piezas.dart';
import 'prestamo_vista.dart';

/// Un artículo que se va a prestar.
class PrestamoItem {
  final Prestable prestable;
  final TextEditingController campo;

  /// De qué venta salió; null si se agregó a mano.
  final int? ventaId;

  /// En un embase, la canastilla que lo lleva dentro.
  final PrestamoItem? canastilla;
  int cantidad;

  /// null = el almacén del préstamo.
  int? almacenId;

  PrestamoItem(
    this.prestable,
    this.cantidad, {
    this.ventaId,
    this.canastilla,
    this.almacenId,
  }) : campo = TextEditingController(text: '$cantidad');

  void poner(int nueva) {
    cantidad = nueva;
    campo.text = '$nueva';
  }

  Map<String, dynamic> aDatos(int almacenDelPrestamo) => {
    'prestable_id': prestable.id,
    'prestable_nombre': prestable.nombre,
    'cantidad': cantidad,
    'almacenes': [
      {
        'almacenes_prestables_id': almacenId ?? almacenDelPrestamo,
        'cantidad': cantidad,
      },
    ],
  };
}

/// Lo que comparten los formularios de préstamo a cliente y a evento: las
/// listas para elegir, las fechas, la garantía, los artículos y las ventas.
mixin PrestamoFormulario<T extends StatefulWidget> on State<T> {
  final formulario = GlobalKey<FormState>();
  final ventaCampo = TextEditingController();
  final garantiaCampo = TextEditingController();
  final items = <PrestamoItem>[];

  List<Opcion> almacenes = [];
  List<Opcion> choferes = [];
  List<Opcion> vehiculos = [];
  List<Prestable> prestables = [];

  int? almacenId;
  int? choferId;
  int? vehiculoId;
  DateTime prestadoEl = DateTime.now();
  DateTime devolverEl = DateTime.now().add(const Duration(days: 7));

  bool guardando = false;
  bool buscandoVenta = false;
  bool _cargando = true;
  bool _fallo = false;

  /// El chofer se presta a su nombre: no puede elegir a otro.
  bool get esChofer => choferes.any((c) => c.id == _usuarioId);
  int? get _usuarioId => context.read<AuthProvider>().user?.id;

  String? get vehiculoNombre =>
      vehiculos.where((v) => v.id == vehiculoId).firstOrNull?.nombre;

  @override
  void initState() {
    super.initState();
    _cargarListas();
  }

  @override
  void dispose() {
    ventaCampo.dispose();
    garantiaCampo.dispose();
    for (final item in items) {
      item.campo.dispose();
    }
    super.dispose();
  }

  Future<void> _cargarListas() async {
    setState(() {
      _cargando = true;
      _fallo = false;
    });
    final api = ApiService();
    var fallo = false;

    Future<List<Map<String, dynamic>>> pedir(String ruta) async {
      try {
        final respuesta = await api.get(ruta);
        if (respuesta.statusCode == 200) {
          dynamic datos = respuesta.data;
          // Unas vienen en data y las paginadas en data.data
          while (datos is Map) {
            datos = datos['data'];
          }
          if (datos is List) return datos.cast<Map<String, dynamic>>();
        }
        debugPrint('❌ $ruta: ${respuesta.statusCode}');
      } catch (e) {
        debugPrint('❌ $ruta: $e');
      }
      fallo = true;
      return const [];
    }

    String unir(List<dynamic> partes, [String separador = ' ']) =>
        partes.where((p) => '${p ?? ''}'.trim().isNotEmpty).join(separador);

    final listas = await Future.wait([
      pedir('/almacenes-prestables/index-json?per_page=100'),
      pedir('/choferes/lista'),
      pedir('/vehiculos?activo=1&per_page=100'),
      pedir('/prestables?per_page=200'),
    ]);
    if (!mounted) return;

    setState(() {
      almacenes = [
        for (final a in listas[0])
          (id: a['id'] as int, nombre: '${a['nombre'] ?? ''}'),
      ];
      choferes = [
        for (final c in listas[1])
          (
            id: c['id'] as int,
            nombre: unir([c['nombre'] ?? c['name'], c['apellido']]),
          ),
      ];
      vehiculos = [
        for (final v in listas[2])
          (id: v['id'] as int, nombre: unir([v['placa'], v['modelo']], ' - ')),
      ];
      prestables = listas[3].map(Prestable.fromJson).toList();

      almacenId ??=
          (almacenes
                      .where(
                        (a) => a.nombre.toLowerCase().contains('distribuidora'),
                      )
                      .firstOrNull ??
                  almacenes.firstOrNull)
              ?.id;
      if (esChofer) choferId = _usuarioId;
      _cargando = false;
      _fallo = fallo;
    });
  }

  // ---------------------------------------------------------------- Ventas

  /// Trae la venta escrita en el campo; avisa si no existe.
  Future<Venta?> buscarVenta() async {
    final id = int.tryParse(ventaCampo.text.trim()) ?? 0;
    FocusScope.of(context).unfocus();
    if (id <= 0) {
      avisarPrestamo(context, 'Escribe el número de la venta', error: true);
      return null;
    }
    setState(() => buscandoVenta = true);
    final ventas = context.read<VentasProvider>();
    await ventas.loadVentaDetalle(id);
    if (!mounted) return null;
    setState(() => buscandoVenta = false);

    // Si falla, el provider conserva la última venta que se abrió
    final venta = ventas.ventaDetalle;
    if (ventas.errorMessage != null || venta == null || venta.id != id) {
      avisarPrestamo(context, 'No se encontró la venta $id', error: true);
      return null;
    }
    return venta;
  }

  /// Agrega las canastillas de la venta y los embases que llevan dentro.
  /// Con [todosLosEmbases] van todos los del producto; si no, solo el primero.
  void agregarDeVenta(Venta venta, {required bool todosLosEmbases}) {
    var agregados = 0;
    for (final detalle in venta.detalles) {
      final suyos = detalle.producto?.prestables ?? const <Prestable>[];
      final cantidad = detalle.cantidad.toInt();
      final canastilla = suyos
          .where((p) => p.tipo.toUpperCase() == 'CANASTILLA')
          .firstOrNull;
      if (canastilla == null || cantidad <= 0) continue;

      final item = PrestamoItem(canastilla, cantidad, ventaId: venta.id);
      items.add(item);
      agregados++;

      final porCanastilla = canastilla.capacidad ?? 0;
      if (porCanastilla <= 0) continue;
      final embases = suyos.where((p) => p.tipo.toUpperCase() == 'EMBASES');
      for (final embase in embases.take(todosLosEmbases ? 99 : 1)) {
        items.add(
          PrestamoItem(
            embase,
            cantidad * porCanastilla,
            ventaId: venta.id,
            canastilla: item,
          ),
        );
        agregados++;
      }
    }
    avisarPrestamo(
      context,
      agregados > 0
          ? 'Venta #${venta.numero} agregada'
          : 'Los productos de esa venta no llevan canastillas',
      error: agregados == 0,
    );
  }

  void quitarItems(bool Function(PrestamoItem item) cuales) {
    final fuera = items.where(cuales).toList();
    items.removeWhere(cuales);
    // Sus campos siguen en pantalla hasta el próximo cuadro
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final item in fuera) {
        item.campo.dispose();
      }
    });
  }

  Widget buildBuscarVenta() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: TextField(
          controller: ventaCampo,
          enabled: !guardando && !buscandoVenta,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => alBuscarVenta(),
          decoration: const InputDecoration(
            labelText: 'Número de venta',
            prefixIcon: Icon(Icons.receipt_long_outlined),
          ),
        ),
      ),
      const SizedBox(width: 10),
      SizedBox(
        width: 110,
        height: 48,
        child: buscandoVenta
            ? const Center(
                child: SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
              )
            : BotonSuave(
                Icons.search,
                'Buscar',
                onTap: guardando ? null : alBuscarVenta,
              ),
      ),
    ],
  );

  /// Qué hace cada pantalla con la venta buscada.
  Future<void> alBuscarVenta();

  // ------------------------------------------------------------- Artículos

  void _cambiarCantidad(PrestamoItem item, int cantidad) => setState(() {
    item.cantidad = cantidad;
    for (final embase in items.where((i) => i.canastilla == item)) {
      embase.poner(cantidad * (item.prestable.capacidad ?? 0));
    }
  });

  Future<void> _agregarItem() async {
    if (prestables.isEmpty) {
      avisarPrestamo(
        context,
        _cargando
            ? 'Espera a que carguen los artículos'
            : 'No hay artículos para prestar',
        error: true,
      );
      return;
    }
    final nuevo = await showDialog<(Prestable, int, int)>(
      context: context,
      builder: (_) => _AgregarDialogo(
        prestables: prestables,
        almacenes: almacenes,
        almacenId: almacenId,
      ),
    );
    if (nuevo == null || !mounted) return;
    final (prestable, cantidad, almacen) = nuevo;

    setState(() {
      final ya = items.where((i) => i.prestable.id == prestable.id).firstOrNull;
      if (ya == null) {
        items.add(PrestamoItem(prestable, cantidad, almacenId: almacen));
      } else {
        ya
          ..almacenId = almacen
          ..poner(cantidad);
      }
    });
  }

  Widget buildItems() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (items.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            'Busca una venta para traer sus canastillas o agrégalas a mano',
            style: TextStyle(
              fontSize: 14,
              color: HomeEstilo.textoSuave(context),
            ),
          ),
        ),
      for (final item in items)
        Padding(
          key: ObjectKey(item),
          padding: const EdgeInsets.only(bottom: 10),
          child: _buildItem(item),
        ),
      BotonSuave(
        Icons.add,
        'Agregar artículo',
        onTap: guardando ? null : _agregarItem,
      ),
    ],
  );

  Widget _buildItem(PrestamoItem item) {
    final suave = HomeEstilo.textoSuave(context);
    final almacen = almacenes
        .where((a) => a.id == item.almacenId && a.id != almacenId)
        .firstOrNull;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
      decoration: HomeEstilo.tarjeta(context),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.prestable.nombre,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  [
                    PrestamoArticulo.nombreTipo(item.prestable.tipo),
                    if (item.canastilla != null)
                      '${item.canastilla!.prestable.capacidad} por canastilla',
                    if (almacen != null) almacen.nombre,
                  ].join(' · '),
                  style: TextStyle(fontSize: 13, color: suave),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 96,
            child: CampoCantidad(
              campo: item.campo,
              nombre: 'Cantidad',
              onCambio: guardando ? null : (n) => _cambiarCantidad(item, n),
            ),
          ),
          IconButton(
            onPressed: guardando
                ? null
                : () => setState(() => quitarItems((i) => i == item)),
            tooltip: 'Quitar ${item.prestable.nombre}',
            icon: Icon(Icons.delete_outline, color: PedidoAviso.rojo(context)),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------------- Datos

  Future<void> _elegirFecha({required bool devolucion}) async {
    final elegida = await DatePickerUtils.showThemedDatePicker(
      context: context,
      initialDate: devolucion ? devolverEl : prestadoEl,
      // No puede volver antes de prestarse
      firstDate: devolucion ? prestadoEl : DateTime(2020),
      lastDate: DateTime(DateTime.now().year + 4),
    );
    if (elegida == null || !mounted) return;
    setState(() {
      if (devolucion) {
        devolverEl = elegida;
      } else {
        prestadoEl = elegida;
        if (devolverEl.isBefore(elegida)) {
          devolverEl = elegida.add(const Duration(days: 7));
        }
      }
    });
  }

  /// Fechas, quién lo lleva, de qué almacén sale y la garantía.
  List<Widget> buildDatos({required bool elegirAlmacen}) {
    final chofer = choferes.where((c) => c.id == choferId).firstOrNull;
    final almacen = almacenes.where((a) => a.id == almacenId).firstOrNull;
    final cargando = _cargando ? 'Cargando...' : 'Sin elegir';

    final campos = <Widget>[
      CampoElegir(
        nombre: 'Fecha del préstamo',
        valor: fechaCorta(prestadoEl),
        icono: Icons.calendar_today_outlined,
        onTap: guardando ? null : () => _elegirFecha(devolucion: false),
      ),
      CampoElegir(
        nombre: 'Devolver hasta',
        valor: fechaCorta(devolverEl),
        icono: Icons.event_available_outlined,
        onTap: guardando ? null : () => _elegirFecha(devolucion: true),
      ),
      if (elegirAlmacen)
        CampoLista(
          nombre: 'Almacén',
          icono: Icons.warehouse_outlined,
          opciones: almacenes,
          elegida: almacenId,
          onCambio: (id) => setState(() => almacenId = id),
          validar: (id) => id == null ? 'Elige el almacén' : null,
        )
      else
        CampoElegir(
          nombre: 'Almacén',
          valor: almacen?.nombre,
          vacio: cargando,
          icono: Icons.warehouse_outlined,
          onTap: null,
        ),
      if (esChofer)
        CampoElegir(
          nombre: 'Chofer (tú)',
          valor: chofer?.nombre,
          icono: Icons.badge_outlined,
          onTap: null,
        )
      else
        CampoLista(
          nombre: 'Chofer (opcional)',
          icono: Icons.badge_outlined,
          opciones: choferes,
          elegida: choferId,
          ninguno: 'Sin chofer',
          onCambio: (id) => setState(() => choferId = id),
        ),
      CampoLista(
        nombre: 'Vehículo (opcional)',
        icono: Icons.local_shipping_outlined,
        opciones: vehiculos,
        elegida: vehiculoId,
        ninguno: 'Sin vehículo',
        onCambio: (id) => setState(() => vehiculoId = id),
      ),
      TextFormField(
        controller: garantiaCampo,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'^\d*[.,]?\d{0,2}')),
        ],
        decoration: const InputDecoration(
          labelText: 'Garantía (opcional)',
          prefixIcon: Icon(Icons.payments_outlined),
          prefixText: 'Bs ',
        ),
      ),
    ];
    return [
      for (final (i, campo) in campos.indexed) ...[
        if (i > 0) const SizedBox(height: 12),
        campo,
      ],
    ];
  }

  /// null si no se pidió garantía.
  double? get garantia {
    final monto = double.tryParse(garantiaCampo.text.replaceAll(',', '.')) ?? 0;
    return monto > 0 ? monto : null;
  }

  /// Aviso con botón para reintentar si alguna lista no cargó.
  Widget? buildFallo() => !_fallo
      ? null
      : Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PedidoAviso(
                icono: Icons.cloud_off_outlined,
                color: PedidoAviso.rojo(context),
                titulo: 'Faltan datos',
                texto:
                    'No se pudieron cargar los almacenes, choferes, '
                    'vehículos o artículos.',
              ),
              const SizedBox(height: 8),
              BotonSuave(Icons.refresh, 'Reintentar', onTap: _cargarListas),
            ],
          ),
        );

  // --------------------------------------------------------------- Guardar

  /// Qué falta para guardar, o null si está completo.
  String? get faltaAlgo {
    if (items.isEmpty) return 'Agrega al menos un artículo';
    final sin = items.where((i) => i.cantidad <= 0).firstOrNull;
    if (sin != null) return 'Escribe la cantidad de ${sin.prestable.nombre}';
    if (almacenId == null) return 'Falta el almacén';
    return null;
  }

  /// Los datos que son iguales en los dos préstamos.
  Map<String, dynamic> get datosComunes => {
    'almacenes_prestables_id': almacenId,
    'fecha_prestamo': diaServidor(prestadoEl),
    'fecha_esperada_devolucion': diaServidor(devolverEl),
    'monto_garantia': garantia,
    'detalles': [for (final item in items) item.aDatos(almacenId!)],
  };

  /// Envía con [crear] y, si se guardó, vuelve a la lista.
  Future<void> guardar(
    Future<bool> Function() crear,
    String? Function() error,
  ) async {
    setState(() => guardando = true);
    final creado = await crear();
    if (!mounted) return;
    setState(() => guardando = false);
    avisarPrestamo(
      context,
      creado ? 'Préstamo creado' : error() ?? 'No se pudo crear el préstamo',
      error: !creado,
    );
    if (creado) Navigator.pop(context, true);
  }
}

/// Elige un artículo, cuántos y de qué almacén.
class _AgregarDialogo extends StatefulWidget {
  final List<Prestable> prestables;
  final List<Opcion> almacenes;
  final int? almacenId;

  const _AgregarDialogo({
    required this.prestables,
    required this.almacenes,
    required this.almacenId,
  });

  @override
  State<_AgregarDialogo> createState() => _AgregarDialogoState();
}

class _AgregarDialogoState extends State<_AgregarDialogo> {
  final _campo = TextEditingController(text: '1');
  int? _prestableId;
  late int? _almacenId = widget.almacenId;
  int _cantidad = 1;

  @override
  void dispose() {
    _campo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prestable = widget.prestables
        .where((p) => p.id == _prestableId)
        .firstOrNull;
    final almacen = _almacenId;
    final listo = prestable != null && almacen != null && _cantidad > 0;
    final acento = HomeEstilo.acento(context);

    return AlertDialog(
      title: const Text('Agregar artículo'),
      scrollable: true,
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            CampoLista(
              nombre: 'Artículo',
              icono: Icons.inventory_2_outlined,
              opciones: [
                for (final p in widget.prestables)
                  (
                    id: p.id,
                    nombre:
                        '${p.nombre} (${PrestamoArticulo.nombreTipo(p.tipo)})',
                  ),
              ],
              elegida: _prestableId,
              onCambio: (id) => setState(() => _prestableId = id),
            ),
            const SizedBox(height: 12),
            CampoLista(
              nombre: 'Almacén',
              icono: Icons.warehouse_outlined,
              opciones: widget.almacenes,
              elegida: _almacenId,
              onCambio: (id) => setState(() => _almacenId = id),
            ),
            const SizedBox(height: 12),
            CampoCantidad(
              campo: _campo,
              nombre: 'Cantidad',
              onCambio: (n) => setState(() => _cantidad = n),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: TextButton.styleFrom(foregroundColor: acento),
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: listo
              ? () => Navigator.pop(context, (prestable, _cantidad, almacen))
              : null,
          style: TextButton.styleFrom(foregroundColor: acento),
          child: const Text('Agregar'),
        ),
      ],
    );
  }
}
