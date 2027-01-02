import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../services/services.dart';
import '../../services/role_based_router.dart';
import '../../utils/date_picker_utils.dart';
import '../../widgets/carrito/carrito_editando_proforma_banner.dart';
import '../../widgets/carrito/carrito_linea.dart';
import '../../widgets/carrito/carrito_total_bar.dart';
import '../../widgets/pedidos/direccion_selector_modal.dart';
import '../../widgets/splash_carga.dart';
import '../../widgets/widgets.dart';
import '../clients/direccion_form_screen_for_client.dart';
import '../cliente/widgets/home/home_estilo.dart';
import 'widgets/direccion_widget.dart';
import 'widgets/fecha_hora_widget.dart';
import 'widgets/pago_widget.dart';
import 'widgets/pedidos_previos.dart';
import 'widgets/resumen_piezas.dart';
import 'widgets/stock_insuficiente_dialog.dart';
import 'widgets/tipo_entrega_widget.dart';

/// Último paso del pedido: entrega, pago y confirmación. También guarda los
/// cambios de una proforma que se está editando.
class ResumenPedidoScreen extends StatefulWidget {
  final PedidoService? pedidoService;

  const ResumenPedidoScreen({super.key, this.pedidoService});

  @override
  State<ResumenPedidoScreen> createState() => _ResumenPedidoScreenState();
}

class _ResumenPedidoScreenState extends State<ResumenPedidoScreen> {
  bool _enviando = false;

  /// Fijo mientras se envía: al terminar bien se deja de editar.
  String _mensajeEnvio = '';

  String _tipoEntrega = 'DELIVERY';
  ClientAddress? _direccion;
  late DateTime _fecha;
  TimeOfDay? _horaInicio;
  TimeOfDay? _horaFin;
  String _observaciones = '';
  String _politicaPago = PoliticaPago.contraEntrega;

  /// La que traía la proforma, para poder volver a ella tras probar otra.
  String? _politicaOriginal;

  late final PedidoService _pedidoService =
      widget.pedidoService ?? PedidoService();
  final ProformaService _proformaService = ProformaService();

  /// Todos los días sin entregas; vacío mientras carga.
  DiasBloqueados _diasBloqueados = const DiasBloqueados();

  /// Los que aplican a este pedido: el retiro en tienda no se bloquea.
  DiasBloqueados get _bloqueados => _tipoEntrega == 'DELIVERY'
      ? _diasBloqueados
      : const DiasBloqueados();

  bool get _esPreventista =>
      (context.read<AuthProvider>().user?.roles ?? const []).any(
        (rol) => rol.toLowerCase() == 'preventista',
      );

  @override
  void initState() {
    super.initState();
    // Primer día con alguna hora libre: hoy o, si ya es tarde, el siguiente
    final fechas = DateTimeUtilService.obtenerFechasParaEntrega(
      _diasBloqueados,
    ).values;
    _fecha = fechas.firstWhere(
      (f) => DateTimeUtilService.primeraHora(f) != null,
      orElse: () => fechas.last,
    );
    _ponerHora(DateTimeUtilService.primeraHora(_fecha));

    // Editando una proforma: partir de SUS datos de entrega
    final proforma = context.read<CarritoProvider>().proformaEditando;
    if (proforma != null) {
      _precargarDesdeProforma(proforma);
    } else {
      _direccion = _direccionPrincipal();
    }
    _cargarDiasBloqueados();
  }

  Future<void> _cargarDiasBloqueados() async {
    final dias = await DiasBloqueadosService().obtener();
    if (!mounted) return;
    setState(() => _diasBloqueados = dias);
    _evitarDiaBloqueado();
  }

  /// En un pedido nuevo pasa al primer día con entregas. Al editar se respeta
  /// la fecha que ya tenía la proforma (el servidor también la acepta).
  void _evitarDiaBloqueado() {
    if (!_bloqueados.contiene(_fecha) ||
        context.read<CarritoProvider>().editandoProforma) {
      return;
    }
    final fechas = DateTimeUtilService.obtenerFechasParaEntrega(
      _bloqueados,
    ).values;
    _cambiarFecha(
      fechas.firstWhere(
        (f) =>
            !_bloqueados.contiene(f) &&
            DateTimeUtilService.primeraHora(f) != null,
        orElse: () => fechas.last,
      ),
    );
  }

  void _precargarDesdeProforma(Pedido proforma) {
    if (proforma.tipoEntrega == 'DELIVERY' ||
        proforma.tipoEntrega == 'PICKUP') {
      _tipoEntrega = proforma.tipoEntrega!;
    }

    if (PoliticaPago.nombres.containsKey(proforma.politicaPago)) {
      _politicaPago = proforma.politicaPago!;
      _politicaOriginal = _politicaPago;
    }

    // Fecha: la solicitada; si ya pasó, hoy (no se programa en el pasado)
    final original =
        (proforma.fechaEntregaSolicitada ?? proforma.fechaProgramada)
            ?.toLocal();
    if (original != null) {
      final hoy = DateUtils.dateOnly(DateTime.now());
      final fecha = DateUtils.dateOnly(original);
      _fecha = fecha.isBefore(hoy) ? hoy : fecha;
    }

    final inicio = _parsearHora(proforma.horaEntregaSolicitada);
    if (inicio != null) {
      _horaInicio = inicio;
      _horaFin = _parsearHora(proforma.horaEntregaSolicitadaFin) ?? inicio;
    }

    _observaciones = proforma.observaciones ?? '';

    // Dirección: la solicitada; si no está entre las del cliente, la principal
    if (_tipoEntrega == 'DELIVERY') {
      final id = proforma.direccionEntregaSolicitadaId ?? proforma.direccionId;
      _direccion =
          _direcciones.where((d) => id != null && d.id == id).firstOrNull ??
          _direccionPrincipal();
    }
  }

  /// "HH:MM[:SS]"
  TimeOfDay? _parsearHora(String? valor) {
    if (valor == null || valor.isEmpty) return null;
    final partes = valor.split(':');
    final h = int.tryParse(partes[0]);
    final m = partes.length > 1 ? int.tryParse(partes[1]) ?? 0 : 0;
    if (h == null || h < 0 || h > 23) return null;
    return TimeOfDay(hour: h, minute: m);
  }

  List<ClientAddress> get _direcciones =>
      context.read<CarritoProvider>().clienteSeleccionado?.direcciones ??
      const [];

  ClientAddress? _direccionPrincipal() =>
      _direcciones.where((d) => d.esPrincipal).firstOrNull ??
      _direcciones.firstOrNull;

  void _ponerHora(int? hora) {
    final valor = hora == null ? null : TimeOfDay(hour: hora, minute: 0);
    _horaInicio = valor;
    _horaFin = valor;
  }

  void _cambiarFecha(DateTime fecha) {
    setState(() {
      _fecha = fecha;
      // Al pasar a hoy, la hora elegida puede haber pasado ya
      final hora = _horaInicio?.hour;
      if (hora == null || !DateTimeUtilService.horaDisponible(fecha, hora)) {
        _ponerHora(DateTimeUtilService.primeraHora(fecha));
      }
    });
  }

  Future<void> _elegirOtraFecha() async {
    final hoy = DateTime.now();
    final bloqueados = _bloqueados;
    final elegida = await DatePickerUtils.showThemedDatePicker(
      context: context,
      // El calendario exige que la fecha inicial se pueda elegir
      initialDate: bloqueados.siguienteLibre(_fecha),
      selectableDayPredicate: (dia) => !bloqueados.contiene(dia),
      firstDate: DateUtils.dateOnly(hoy),
      lastDate: hoy.add(const Duration(days: 365)),
      helpText: 'Elige la fecha de entrega',
    );
    if (elegida != null && mounted) _cambiarFecha(elegida);
  }

  Future<void> _elegirDireccion() async {
    final elegida = await DireccionSelectorModal.mostrar(
      context,
      direcciones: _direcciones,
      elegida: _direccion,
    );
    if (elegida != null && mounted) setState(() => _direccion = elegida);
  }

  /// Registra una dirección y la deja elegida para este pedido.
  Future<void> _agregarDireccion() async {
    final carrito = context.read<CarritoProvider>();
    final clientes = context.read<ClientProvider>();
    final cliente = carrito.clienteSeleccionado;
    if (cliente == null) return;

    final creada = await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DireccionFormScreenForClient(clientId: cliente.id),
      ),
    );
    if (creada != true || !mounted) return;

    final antes = {for (final d in _direcciones) d.id};
    final actualizado = await clientes.getClient(cliente.id);
    if (!mounted) return;
    if (actualizado == null) {
      _avisar(
        'La dirección se guardó, pero no pudimos cargarla. '
        'Vuelve al carrito y entra de nuevo.',
      );
      return;
    }
    carrito.setClienteSeleccionado(actualizado);
    setState(() {
      _direccion =
          _direcciones.where((d) => !antes.contains(d.id)).firstOrNull ??
          _direccion ??
          _direccionPrincipal();
    });
  }

  void _avisar(String mensaje) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
  }

  Future<void> _confirmar() async {
    final carrito = context.read<CarritoProvider>();
    final editando = carrito.editandoProforma;

    if (carrito.isEmpty) return _avisar('El carrito está vacío');
    if (_tipoEntrega == 'DELIVERY' && _direccion == null) {
      return _avisar('Elige una dirección de entrega');
    }
    final hora = _horaInicio;
    // Al editar se respeta la hora que ya tenía la proforma
    if (hora == null ||
        (!editando && !DateTimeUtilService.horaDisponible(_fecha, hora.hour))) {
      return _avisar('Elige una hora de entrega que no haya pasado');
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _enviando = true;
      _mensajeEnvio = editando
          ? 'Guardando los cambios…'
          : 'Enviando el pedido…';
    });
    var enviado = false;
    try {
      final respuesta = _esPreventista
          ? await _enviarComoPreventista(carrito)
          : await _enviarComoCliente(carrito);
      if (respuesta == null || !mounted) return;

      final pedido = respuesta.data;
      if (respuesta.success && pedido != null) {
        enviado = true;
        carrito.limpiarCarrito();
        if (editando) carrito.limpiarProformaEditando();
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/pedido-creado',
          (route) => route.isFirst,
          arguments: {'pedido': pedido, 'esActualizacion': editando},
        );
      } else if (respuesta.message.contains('Stock insuficiente')) {
        StockInsuficienteDialog.mostrar(context, respuesta);
      } else {
        _avisar(
          respuesta.message.isNotEmpty
              ? respuesta.message
              : editando
              ? 'No se pudo actualizar la proforma'
              : 'No se pudo crear el pedido',
        );
      }
    } catch (e) {
      if (mounted) _avisar('Error inesperado: $e');
    } finally {
      // Si salió bien, el camión sigue hasta que se ve la pantalla siguiente
      if (mounted && !enviado) setState(() => _enviando = false);
    }
  }

  int? get _direccionId => _tipoEntrega == 'DELIVERY' ? _direccion?.id : null;

  Future<ApiResponse<Pedido>> _enviarComoPreventista(CarritoProvider carrito) {
    final cliente = carrito.clienteSeleccionado;
    if (cliente == null) throw Exception('Cliente no seleccionado');

    final items = carrito.itemsParaProforma();
    final observaciones = _observaciones.isEmpty ? null : _observaciones;
    final proformaId = carrito.proformaEditandoId;
    return proformaId != null
        ? _proformaService.actualizarProforma(
            proformaId: proformaId,
            clienteId: cliente.id,
            items: items,
            tipoEntrega: _tipoEntrega,
            fechaProgramada: _fecha,
            direccionId: _direccionId,
            horaInicio: _horaInicio,
            horaFin: _horaFin,
            observaciones: observaciones,
            politicaPago: _politicaPago,
          )
        : _proformaService.crearProforma(
            clienteId: cliente.id,
            items: items,
            tipoEntrega: _tipoEntrega,
            fechaProgramada: _fecha,
            direccionId: _direccionId,
            horaInicio: _horaInicio,
            horaFin: _horaFin,
            observaciones: observaciones,
            politicaPago: _politicaPago,
          );
  }

  /// null = el cliente decidió no seguir.
  Future<ApiResponse<Pedido>?> _enviarComoCliente(
    CarritoProvider carrito,
  ) async {
    final clienteId = context.read<AuthProvider>().user?.clienteId;
    if (clienteId == null) {
      throw Exception('No se pudo identificar al cliente');
    }

    // El permiso de crédito pudo cambiar desde que se abrió el carrito
    if (_politicaPago == PoliticaPago.credito) {
      final cliente = await context.read<ClientProvider>().getClient(clienteId);
      if (cliente == null) {
        throw Exception('No se pudieron cargar los datos del cliente');
      }
      if (!mounted) return null;
      if (!cliente.puedeTenerCredito) {
        if (!await _confirmarSinCredito() || !mounted) return null;
        setState(() => _politicaPago = PoliticaPago.contraEntrega);
      }
    }

    final items = carrito.getItemsParaPedido();
    final proformaId = carrito.proformaEditandoId;
    return proformaId != null
        ? _pedidoService.actualizarProforma(
            proformaId: proformaId,
            clienteId: clienteId,
            items: items,
            tipoEntrega: _tipoEntrega,
            fechaProgramada: _fecha,
            direccionId: _direccionId,
            horaInicio: _horaInicio,
            horaFin: _horaFin,
            observaciones: _observaciones,
            politicaPago: _politicaPago,
          )
        : _pedidoService.crearPedido(
            clienteId: clienteId,
            items: items,
            tipoEntrega: _tipoEntrega,
            fechaProgramada: _fecha,
            direccionId: _direccionId,
            horaInicio: _horaInicio,
            horaFin: _horaFin,
            observaciones: _observaciones,
            politicaPago: _politicaPago,
          );
  }

  Future<bool> _confirmarSinCredito() async {
    final seguir = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Crédito no disponible'),
        content: const Text(
          'Tu cuenta no tiene crédito habilitado. '
          '¿Quieres hacer el pedido con pago contra entrega?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Volver'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Pagar contra entrega'),
          ),
        ],
      ),
    );
    return seguir ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final carrito = context.watch<CarritoProvider>();
    final cliente = carrito.clienteSeleccionado;
    final editando = carrito.editandoProforma;
    // Los trae el carrito antes de abrir esta pantalla
    final previos = ModalRoute.of(context)?.settings.arguments;
    final esPreventista = _esPreventista;
    final esCliente = RoleBasedRouter.hasRole(
      context.read<AuthProvider>().user,
      'cliente',
    );

    final resumen = Scaffold(
      appBar: const CustomGradientAppBar(title: 'Resumen del pedido'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (editando) ...[
              CarritoEditandoProformaBanner(carritoProvider: carrito),
              const SizedBox(height: 12),
            ],
            if (esPreventista && cliente != null) _buildCliente(cliente),
            if (cliente != null)
              PedidosPrevios(
                clienteId: cliente.id,
                excepto: carrito.proformaEditandoId,
                propio: esCliente,
                pedidos: previos is List<Pedido> ? previos : null,
                margen: esPreventista
                    ? const EdgeInsets.only(top: 12)
                    : const EdgeInsets.only(bottom: 20),
              ),
            ResumenTitulo('Entrega', arriba: esPreventista ? 20 : 0),
            TipoEntregaWidget(
              tipoEntregaSeleccionado: _tipoEntrega,
              onTipoEntregaChanged: (tipo) {
                setState(() {
                  _tipoEntrega = tipo;
                  if (tipo == 'DELIVERY') _direccion ??= _direccionPrincipal();
                });
                _evitarDiaBloqueado();
              },
            ),
            if (_tipoEntrega == 'DELIVERY') ...[
              const SizedBox(height: 10),
              DireccionWidget(
                direccion: _direccion,
                cantidadDirecciones: cliente?.direcciones?.length ?? 0,
                onCambiar: _elegirDireccion,
                // Por ahora solo la empresa registra direcciones nuevas
                onAgregar: esCliente ? null : _agregarDireccion,
              ),
            ],
            ResumenTitulo(
              _tipoEntrega == 'DELIVERY'
                  ? '¿Cuándo lo entregamos?'
                  : '¿Cuándo lo retiras?',
            ),
            FechaHoraWidget(
              fecha: _fecha,
              inicio: _horaInicio,
              fin: _horaFin,
              permitirOtraFecha: esPreventista,
              bloqueados: _bloqueados,
              onFecha: _cambiarFecha,
              onHora: (hora) => setState(() => _ponerHora(hora)),
              onOtraFecha: _elegirOtraFecha,
            ),
            const ResumenTitulo('Forma de pago'),
            PagoWidget(
              cliente: cliente,
              politica: _politicaPago,
              politicaOriginal: _politicaOriginal,
              esPreventista: esPreventista,
              onPolitica: (politica) =>
                  setState(() => _politicaPago = politica),
            ),
            const ResumenTitulo('Observaciones'),
            _buildObservaciones(),
            ResumenTitulo('Productos (${carrito.items.length})'),
            _buildProductos(carrito, esPreventista),
          ],
        ),
      ),
      bottomNavigationBar: CarritoTotalBar(
        total: carrito.total,
        ahorro: carrito.carrito.ahorro,
        isLoading: _enviando,
        checkoutLabel: editando ? 'Guardar cambios' : 'Confirmar pedido',
        onCheckout: _confirmar,
      ),
    );

    return SplashEncima(
      mensaje: _enviando ? _mensajeEnvio : null,
      child: resumen,
    );
  }

  Widget _buildCliente(Client cliente) {
    final suave = HomeEstilo.textoSuave(context);
    final telefono = cliente.telefono ?? '';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: HomeEstilo.tarjeta(context),
      child: Row(
        children: [
          Icon(Icons.storefront_outlined, color: HomeEstilo.acento(context)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pedido para',
                  style: TextStyle(fontSize: 12, color: suave),
                ),
                Text(
                  cliente.nombre,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (telefono.isNotEmpty)
                  Text(telefono, style: TextStyle(fontSize: 13, color: suave)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildObservaciones() {
    OutlineInputBorder borde(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(HomeEstilo.radio),
      borderSide: BorderSide(color: color),
    );
    return TextFormField(
      initialValue: _observaciones,
      minLines: 2,
      maxLines: 4,
      onChanged: (texto) => _observaciones = texto,
      decoration: InputDecoration(
        hintText: 'Opcional. Ej.: tocar el timbre del portón',
        hintStyle: TextStyle(
          fontSize: 14,
          color: HomeEstilo.textoSuave(context),
        ),
        filled: true,
        fillColor: Theme.of(context).cardColor,
        contentPadding: const EdgeInsets.all(12),
        border: borde(HomeEstilo.borde(context)),
        enabledBorder: borde(HomeEstilo.borde(context)),
        focusedBorder: borde(HomeEstilo.acento(context)),
      ),
    );
  }

  Widget _buildProductos(CarritoProvider carrito, bool esPreventista) {
    return Container(
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        children: [
          for (final (i, item) in carrito.items.indexed) ...[
            if (i > 0) Divider(height: 1, color: HomeEstilo.borde(context)),
            CarritoLinea(
              item: item,
              esPreventista: esPreventista,
              soloLectura: true,
            ),
          ],
        ],
      ),
    );
  }
}
