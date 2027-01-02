import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../services/role_based_router.dart';
import '../../widgets/map_location_selector.dart';
import '../../widgets/splash_carga.dart';
import '../../widgets/widgets.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../products/widgets/catalogo_grilla.dart';
import '../products/widgets/rangos_precio.dart';
import '../ventas/venta_detalle_screen.dart';
import 'helpers/estado_cliente.dart';
import 'helpers/formatters.dart';
import 'widgets/dialogs.dart';
import 'widgets/entrega_piezas.dart';
import 'widgets/pago_widget.dart';
import 'widgets/pedido_estado_etiqueta.dart';
import 'widgets/pedido_piezas.dart';
import 'widgets/recorrido_pedido.dart';
import 'widgets/resumen_piezas.dart';

/// Detalle de un pedido: estado, entrega, productos y total.
class PedidoDetalleScreen extends StatefulWidget {
  final int pedidoId;

  const PedidoDetalleScreen({super.key, required this.pedidoId});

  @override
  State<PedidoDetalleScreen> createState() => _PedidoDetalleScreenState();
}

class _PedidoDetalleScreenState extends State<PedidoDetalleScreen> {
  /// Se están trayendo los productos al carrito o extendiendo la reserva.
  bool _ocupado = false;

  /// Se está anulando o rechazando.
  bool _anulando = false;

  /// El cliente ya sabe quién es: sus datos solo le sirven al preventista.
  late final bool _esCliente =
      (context.read<AuthProvider>().user?.roles ?? const []).any(
        (rol) => rol.toLowerCase() == 'cliente',
      );

  /// El cliente anula el suyo; preventistas y administradores rechazan. El
  /// servidor aplica la misma regla.
  late final bool _puedeAnular =
      _esCliente ||
      RoleBasedRouter.hasAnyRole(context.read<AuthProvider>().user, const [
        'preventista',
        'admin',
        'Super Admin',
      ]);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _cargar();
    });
  }

  Future<void> _cargar() =>
      context.read<PedidoProvider>().loadPedido(widget.pedidoId);

  void _avisar(String mensaje) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
  }

  /// Abre el carrito con los productos del pedido: ahí se cambian y se guardan.
  Future<void> _editar(Pedido pedido) async {
    final carrito = context.read<CarritoProvider>();
    setState(() => _ocupado = true);
    var cargado = false;
    try {
      cargado = await carrito.cargarProformaEnCarrito(pedido);
    } catch (e) {
      debugPrint('❌ [PedidoDetalle] Error al editar productos: $e');
    }
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (!cargado) {
      _avisar(carrito.errorMessage ?? 'No se pudo abrir el pedido para editar');
      return;
    }
    await Navigator.pushNamed(context, '/carrito');
    // Al volver sin guardar, por si cambió en el servidor
    if (mounted) await _cargar();
  }

  Future<void> _extenderReserva() async {
    final pedidos = context.read<PedidoProvider>();
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Extender reserva'),
        content: const Text(
          '¿Quieres que guardemos estos productos por más tiempo?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Extender'),
          ),
        ],
      ),
    );
    if (confirmado != true || !mounted) return;
    setState(() => _ocupado = true);
    final bien = await pedidos.extenderReserva(widget.pedidoId);
    if (!mounted) return;
    setState(() => _ocupado = false);
    _avisar(
      bien
          ? 'Reserva extendida'
          : pedidos.errorMessage ?? 'No se pudo extender la reserva',
    );
  }

  Future<void> _anular() async {
    final pedidos = context.read<PedidoProvider>();
    final motivo = await pedirMotivo(
      context,
      titulo: _esCliente ? '¿Anular tu pedido?' : '¿Rechazar este pedido?',
      texto: _esCliente
          ? 'Ya no lo prepararemos. Si lo quieres de nuevo tendrás que hacer '
                'otro pedido.'
          : 'Se liberan los productos reservados y se avisa al cliente. No se '
                'puede deshacer.',
      accion: _esCliente ? 'Anular pedido' : 'Rechazar pedido',
    );
    if (motivo == null || !mounted) return;

    setState(() => _anulando = true);
    // Un mínimo a la vista: si responde al instante solo se vería un parpadeo
    final (bien, _) = await (
      pedidos.anularProforma(widget.pedidoId, motivo),
      Future<void>.delayed(const Duration(milliseconds: 800)),
    ).wait;
    final error = pedidos.errorMessage;
    // Aunque falle: pudo cambiar en el servidor (ya aprobado, por ejemplo)
    if (mounted) await _cargar();
    if (!mounted) return;
    setState(() => _anulando = false);
    _avisar(
      bien
          ? (_esCliente ? 'Pedido anulado' : 'Pedido rechazado')
          : error ?? 'No se pudo completar. Intenta de nuevo',
    );
  }

  void _verVenta(int ventaId) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => VentaDetalleScreen(ventaId: ventaId)),
  );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PedidoProvider>();
    // El provider guarda el último que se abrió: hasta que llegue este no vale
    final actual = provider.pedidoActual;
    final pedido = actual?.id == widget.pedidoId ? actual : null;

    final pantalla = Scaffold(
      appBar: CustomGradientAppBar(title: 'Pedido #${widget.pedidoId}'),
      body: pedido != null
          ? _buildDetalle(pedido)
          : provider.errorMessage != null && !provider.isLoading
          ? CatalogoMensaje(
              icono: Icons.cloud_off_outlined,
              titulo: 'No se pudo cargar el pedido',
              detalle: provider.errorMessage,
              accion: 'Reintentar',
              onAccion: _cargar,
            )
          : Center(
              child: CircularProgressIndicator(
                color: HomeEstilo.acento(context),
              ),
            ),
      bottomNavigationBar: pedido == null ? null : _buildAcciones(pedido),
    );

    return SplashEncima(
      mensaje: !_anulando
          ? null
          : _esCliente
          ? 'Anulando tu pedido…'
          : 'Rechazando el pedido y avisando al cliente…',
      child: pantalla,
    );
  }

  Widget _buildDetalle(Pedido pedido) {
    final aviso = _buildAviso(pedido);
    final observaciones = pedido.observaciones?.trim() ?? '';

    return RefreshIndicator(
      onRefresh: _cargar,
      color: HomeEstilo.acento(context),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          if (_esCliente) ...[
            RecorridoPedido(
              estado: EstadoCliente.dePedido(pedido),
              pedidoId: pedido.id,
              pedidoFecha: pedido.fechaCreacion,
              compraId: EstadoCliente.compraDe(pedido),
              compraFecha: pedido.venta?.fecha,
              retiro: pedido.tipoEntrega == 'PICKUP',
            ),
            const SizedBox(height: 12),
          ],
          if (aviso != null) ...[aviso, const SizedBox(height: 12)],
          _buildDatos(pedido),
          if (!_esCliente && pedido.cliente != null) ...[
            const ResumenTitulo('Cliente'),
            ClienteTarjeta(
              nombre: pedido.cliente!.nombre,
              foto: pedido.cliente!.fotoPerfil,
              localidad: pedido.cliente!.localidad?.nombre,
              telefono: pedido.cliente!.telefono,
            ),
          ],
          ResumenTitulo(pedido.tipoEntrega == 'PICKUP' ? 'Retiro' : 'Entrega'),
          _buildEntrega(pedido),
          ResumenTitulo('Productos (${pedido.detalles.length})'),
          PedidoProductos([
            for (final item in pedido.detalles) PedidoLinea.pedido(item),
          ]),
          if (pedido.reservas.isNotEmpty) ...[
            const ResumenTitulo('Productos reservados'),
            _buildReservas(pedido),
          ],
          if (observaciones.isNotEmpty) ...[
            const ResumenTitulo('Observaciones'),
            PedidoTexto(observaciones),
          ],
          const SizedBox(height: 24),
          PedidoDatos.totales(
            context,
            subtotal: pedido.subtotal,
            descuento: pedido.descuento,
            total: pedido.total,
          ),
          if (_puedeAnular && pedido.puedeAnularse) ...[
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: _ocupado ? null : _anular,
              style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                foregroundColor: PedidoAviso.rojo(context),
              ),
              icon: const Icon(Icons.cancel_outlined, size: 20),
              label: Text(_esCliente ? 'Anular pedido' : 'Rechazar pedido'),
            ),
          ],
        ],
      ),
    );
  }

  Widget? _buildAviso(Pedido pedido) {
    final rechazo = pedido.motivoRechazo;
    if (pedido.estadoCodigo == 'RECHAZADA' || rechazo.isNotEmpty) {
      return PedidoAviso(
        icono: Icons.cancel_outlined,
        titulo: _esCliente && EstadoCliente.compraDe(pedido) != null
            ? 'Compra anulada'
            : !pedido.anuladoPorCliente
            ? 'Pedido rechazado'
            : _esCliente
            ? 'Anulaste este pedido'
            : 'Anulado por el cliente',
        texto: rechazo.isEmpty ? 'No se indicó el motivo.' : rechazo,
        color: PedidoAviso.rojo(context),
      );
    }
    // Al cliente se lo explica el recorrido
    if (pedido.estadoCodigo == 'PENDIENTE' && !_esCliente) {
      return const PedidoAviso(
        texto:
            'Está pendiente de aprobación. Todavía se pueden cambiar los '
            'productos.',
      );
    }
    return null;
  }

  Widget _buildDatos(Pedido pedido) {
    final pago = PoliticaPago.nombres[pedido.politicaPago];
    final creador = pedido.usuarioCreador?.name;
    return PedidoDatos([
      // El cliente ya lo ve en el recorrido
      if (!_esCliente) ('Estado', PedidoEstadoEtiqueta(pedido)),
      (
        'Hecho el',
        PedidoDatos.texto(
          DateFormat(
            'dd/MM/yyyy, HH:mm',
          ).format(pedido.fechaCreacion.toLocal()),
        ),
      ),
      if (pedido.puedeVencer)
        (
          'Vence',
          PedidoDatos.texto(PedidosFormatters.dia(pedido.fechaVencimiento!)),
        ),
      if (pago != null) ('Pago', PedidoDatos.texto(pago)),
      if (!_esCliente && pedido.esVenta)
        ('Venta', PedidoDatos.texto('#${pedido.ventaId}')),
      if (!_esCliente) ...[
        if (pedido.preventista != null)
          ('Preventista', PedidoDatos.texto(pedido.preventista!)),
        if (creador != null) ('Creado por', PedidoDatos.texto(creador)),
      ],
    ]);
  }

  Widget _buildEntrega(Pedido pedido) {
    final cliente = pedido.cliente;
    final fecha = pedido.fechaEntregaSolicitada;
    return EntregaTarjeta(
      retiro: pedido.tipoEntrega == 'PICKUP',
      cuando: fecha == null
          ? null
          : PedidosFormatters.cuando(fecha, pedido.horaEntregaSolicitada),
      direccion: pedido.direccionEntrega,
      enMapa: (latitud, longitud) => MapLocation(
        latitude: latitud,
        longitude: longitud,
        title: cliente?.nombre ?? 'Entrega',
        subtitle: '${pedido.id}',
        isSelected: false,
        razonSocial: cliente?.razonSocial,
        telefono: cliente?.telefono,
        ventaId: pedido.id,
        markerColor: '#1E90FF',
        fotoPerfil: EntregaTarjeta.urlFoto(cliente?.fotoPerfil),
      ),
    );
  }

  Widget _buildReservas(Pedido pedido) {
    return PedidoDatos([
      for (final reserva in pedido.reservas)
        (
          '${reserva.cantidad} u.',
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              PedidoDatos.texto(reserva.producto?.nombre ?? 'Producto'),
              Text(
                reserva.estaVencida
                    ? 'Reserva vencida'
                    : 'Quedan ${reserva.tiempoRestanteFormateado}',
                style: TextStyle(
                  fontSize: 13,
                  color: reserva.estaVencida
                      ? PedidoAviso.rojo(context)
                      : RangoEnCarrito.verde(context),
                ),
              ),
            ],
          ),
        ),
    ]);
  }

  Widget? _buildAcciones(Pedido pedido) {
    final ventaId = pedido.venta?.id ?? pedido.ventaId;
    final editable = pedido.estadoCodigo == 'PENDIENTE';
    final extender = pedido.puedeExtenderReservas;
    // Solo se extiende la reserva de un pedido pendiente, que es editable
    if (!editable && ventaId == null) return null;

    final secundaria = extender ? ('Extender reserva', _extenderReserva) : null;
    return editable
        ? BarraAccion(
            texto: 'Editar productos',
            ocupado: _ocupado,
            onTap: () => _editar(pedido),
            secundaria: secundaria,
          )
        : BarraAccion(
            texto: _esCliente ? 'Ver mi compra' : 'Ver la venta',
            onTap: () => _verVenta(ventaId!),
          );
  }
}
