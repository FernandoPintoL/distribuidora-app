import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../models/prestable.dart';
import '../../providers/providers.dart';
import '../../services/print_service.dart';
import '../../services/role_based_router.dart';
import '../../widgets/map_location_selector.dart';
import '../../widgets/notificaciones/notificacion_tile.dart'
    show confirmarEliminacion;
import '../../widgets/splash_carga.dart';
import '../../widgets/widgets.dart';
import '../chofer/crear_prestamo_cliente_screen.dart';
import '../chofer/crear_prestamo_evento_screen.dart';
import '../chofer/entrega_detalle/confirmar_entrega_venta_screen.dart';
import '../chofer/widgets/prestamo_piezas.dart' show avisarPrestamo;
import '../cliente/widgets/home/home_estilo.dart';
import '../pedidos/helpers/estado_cliente.dart';
import '../pedidos/helpers/formatters.dart';
import '../pedidos/widgets/entrega_piezas.dart';
import '../pedidos/widgets/pago_widget.dart';
import '../pedidos/widgets/pedido_estado_etiqueta.dart';
import '../pedidos/widgets/pedido_piezas.dart';
import '../pedidos/widgets/recorrido_pedido.dart';
import '../pedidos/widgets/resumen_piezas.dart';
import '../products/widgets/catalogo_grilla.dart';
import 'venta_detalle/confirmacion_tarjeta.dart';
import 'widgets/venta_prestamos.dart';

/// Detalle de una venta: estado, entrega, productos y total.
///
/// Lo ven el cliente, el preventista y el chofer; los dos últimos además
/// manejan lo registrado en cada visita.
class VentaDetalleScreen extends StatefulWidget {
  final int ventaId;

  const VentaDetalleScreen({super.key, required this.ventaId});

  @override
  State<VentaDetalleScreen> createState() => _VentaDetalleScreenState();
}

class _VentaDetalleScreenState extends State<VentaDetalleScreen> {
  bool _descargando = false;
  bool _eliminando = false;

  late final bool _esCliente =
      (context.read<AuthProvider>().user?.roles ?? const []).any(
        (rol) => rol.toLowerCase() == 'cliente',
      );

  /// Solo choferes y administradores corrigen o eliminan lo registrado; el
  /// servidor aplica la misma regla.
  late final bool _gestionaVisitas = RoleBasedRouter.hasAnyRole(
    context.read<AuthProvider>().user,
    const ['chofer', 'admin', 'Super Admin'],
  );

  /// El preventista consulta la entrega, no la registra.
  late final bool _registraVisitas =
      _gestionaVisitas ||
      !RoleBasedRouter.hasRole(
        context.read<AuthProvider>().user,
        'preventista',
      );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _cargar();
    });
  }

  Future<void> _cargar() =>
      context.read<VentasProvider>().loadVentaDetalle(widget.ventaId);

  Future<void> _descargarNota() async {
    setState(() => _descargando = true);
    var bien = false;
    try {
      bien = await SplashCarga.mientras(
        context,
        _esCliente
            ? 'Descargando tu comprobante…'
            : 'Descargando la nota de venta…',
        PrintService().downloadDocument(
          documentoId: widget.ventaId,
          documentType: PrintDocumentType.venta,
          format: PrintFormat.ticket80,
        ),
      );
    } catch (e) {
      debugPrint('❌ [VentaDetalle] Error al descargar la nota: $e');
    }
    if (!mounted) return;
    setState(() => _descargando = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(switch ((bien, _esCliente)) {
            (true, true) => 'Comprobante descargado',
            (true, false) => 'Nota de venta descargada',
            (false, true) => 'No se pudo descargar el comprobante',
            (false, false) => 'No se pudo descargar la nota',
          }),
        ),
      );
  }

  /// Registra una visita nueva o, con [confirmacion], corrige una anterior.
  Future<void> _registrarEntrega(
    Venta venta, [
    EntregaVentaConfirmacion? confirmacion,
  ]) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ConfirmarEntregaVentaScreen(
          entregaId: confirmacion?.entregaId ?? venta.entregaId ?? 0,
          venta: venta,
          visita: confirmacion,
        ),
      ),
    );
    if (mounted) await _cargar();
  }

  Future<void> _eliminarEntrega(
    Venta venta,
    EntregaVentaConfirmacion confirmacion,
  ) async {
    final confirmado = await confirmarEliminacion(
      context,
      titulo: '¿Eliminar esta entrega registrada?',
      texto:
          'Se borran su resultado, sus pagos y sus fotos, y la venta vuelve a '
          'su estado anterior. No se puede deshacer.',
      accion: 'Eliminar',
    );
    if (!confirmado || !mounted) return;
    setState(() => _eliminando = true);
    // Un mínimo a la vista: si responde al instante solo se vería un parpadeo
    final (respuesta, _) = await (
      context.read<EntregaProvider>().eliminarVisita(
        ventaId: venta.id,
        visitaId: confirmacion.id,
      ),
      Future<void>.delayed(const Duration(milliseconds: 800)),
    ).wait;
    if (!mounted) return;
    if (respuesta.success) {
      await _cargar();
      if (!mounted) return;
    }
    setState(() => _eliminando = false);
    avisarPrestamo(
      context,
      respuesta.success ? 'Entrega eliminada' : respuesta.message,
      error: !respuesta.success,
    );
  }

  /// Cliente "EVENTOS": sus ventas se prestan como préstamo de evento.
  static const _clienteEventosId = 51;

  /// Si algún producto de la venta lleva canastilla (envase prestable).
  bool _tienePrestables(Venta venta) => venta.detalles.any(
    (d) => (d.producto?.prestables ?? const <Prestable>[]).any(
      (p) => p.tipo.toUpperCase() == 'CANASTILLA',
    ),
  );

  /// Abre el formulario de préstamo con la venta cargada y, al volver, recarga.
  Future<void> _registrarPrestamo(Venta venta) async {
    final esEvento = venta.cliente?.id == _clienteEventosId;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => esEvento
            ? CrearPrestamoEventoScreen(venta: venta)
            : CrearPrestamoClienteScreen(venta: venta),
      ),
    );
    if (mounted) await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<VentasProvider>();
    // El provider guarda la última que se abrió: hasta que llegue esta no vale
    final actual = provider.ventaDetalle;
    final venta = actual?.id == widget.ventaId ? actual : null;

    final pantalla = Scaffold(
      appBar: CustomGradientAppBar(
        title: '${_esCliente ? 'Compra' : 'Venta'} #${widget.ventaId}',
      ),
      body: venta != null
          ? _buildDetalle(venta)
          : provider.errorMessage != null && !provider.isLoadingDetalle
          ? CatalogoMensaje(
              icono: Icons.cloud_off_outlined,
              titulo: 'No se pudo cargar la ${_esCliente ? 'compra' : 'venta'}',
              detalle: provider.errorMessage,
              accion: 'Reintentar',
              onAccion: _cargar,
            )
          : Center(
              child: CircularProgressIndicator(
                color: HomeEstilo.acento(context),
              ),
            ),
      bottomNavigationBar: venta == null
          ? null
          : BarraAccion(
              texto: _esCliente
                  ? 'Descargar comprobante'
                  : 'Descargar nota de venta',
              ocupado: _descargando,
              onTap: _descargarNota,
            ),
    );

    return SplashEncima(
      mensaje: _eliminando ? 'Eliminando la entrega registrada…' : null,
      child: pantalla,
    );
  }

  Widget _buildDetalle(Venta venta) {
    final anulada =
        venta.estadoDocumentoObj?.codigo?.toUpperCase().startsWith('ANULAD') ??
        false;
    final observaciones = venta.observaciones?.trim() ?? '';
    final cliente = venta.cliente;
    final estado = _esCliente ? EstadoCliente.deVenta(venta) : null;
    final pedidoId = _pedidoDe(venta);

    return RefreshIndicator(
      onRefresh: _cargar,
      color: HomeEstilo.acento(context),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          if (_esCliente && estado != null && pedidoId != null) ...[
            RecorridoPedido(
              estado: estado,
              pedidoId: pedidoId,
              pedidoFecha: venta.proforma?.fechaCreacion,
              compraId: venta.id,
              compraFecha: venta.fecha,
              retiro: venta.proforma?.tipoEntrega == 'PICKUP',
            ),
            const SizedBox(height: 12),
          ],
          if (anulada) ...[
            // Al anular, el motivo queda en las observaciones de la venta
            PedidoAviso(
              icono: Icons.cancel_outlined,
              titulo: _esCliente ? 'Compra anulada' : 'Venta anulada',
              texto: observaciones.isEmpty
                  ? 'No se indicó el motivo.'
                  : observaciones,
              color: PedidoAviso.rojo(context),
            ),
            const SizedBox(height: 12),
          ],
          // Sin pedido no hay recorrido que lo explique
          if (pedidoId == null && !anulada && estado?.ayuda != null) ...[
            PedidoAviso(titulo: estado!.texto, texto: estado.ayuda!),
            const SizedBox(height: 12),
          ],
          _buildDatos(venta),
          if (!_esCliente && cliente != null) ...[
            const ResumenTitulo('Cliente'),
            ClienteTarjeta(
              nombre: cliente.nombre,
              foto: cliente.fotoPerfil,
              localidad:
                  venta.direccionCliente?.localidad?.nombre ??
                  cliente.localidad?.nombre,
              telefono: cliente.telefono,
            ),
          ],
          ..._buildEntrega(venta),
          ResumenTitulo('Productos (${venta.detalles.length})'),
          PedidoProductos([
            for (final detalle in venta.detalles) PedidoLinea.venta(detalle),
          ]),
          // Préstamos de envases/prestables hechos con esta venta
          if (!_esCliente &&
              (venta.prestamos.isNotEmpty || _tienePrestables(venta))) ...[
            ResumenTitulo('Préstamos (${venta.prestamos.length})'),
            if (venta.prestamos.isNotEmpty) VentaPrestamos(venta.prestamos),
            // Solo si no hay ya un préstamo vigente de esta venta
            if (!anulada &&
                _tienePrestables(venta) &&
                !venta.prestamos.any((p) => p.estado != 'CANCELADO'))
              BotonSuave(
                Icons.add,
                'Registrar préstamo',
                onTap: () => _registrarPrestamo(venta),
              ),
          ],
          if (observaciones.isNotEmpty && !anulada) ...[
            const ResumenTitulo('Observaciones'),
            PedidoTexto(observaciones),
          ],
          const SizedBox(height: 24),
          PedidoDatos.totales(
            context,
            subtotal: venta.subtotal,
            descuento: venta.descuento,
            total: venta.total,
          ),
          if (!_esCliente && venta.confirmaciones.isNotEmpty) ...[
            const ResumenTitulo('Entregas registradas'),
            for (final confirmacion in venta.confirmaciones)
              ConfirmacionTarjeta(
                confirmacion: confirmacion,
                onEditar: _gestionaVisitas
                    ? () => _registrarEntrega(venta, confirmacion)
                    : null,
                onEliminar: _gestionaVisitas
                    ? () => _eliminarEntrega(venta, confirmacion)
                    : null,
              ),
            if (_registraVisitas)
              BotonSuave(
                Icons.add,
                'Registrar otra entrega',
                onTap: () => _registrarEntrega(venta),
              ),
          ],
        ],
      ),
    );
  }

  /// null = compra directa, no viene de un pedido.
  int? _pedidoDe(Venta venta) => venta.proformaId ?? venta.proforma?.id;

  Widget _buildDatos(Venta venta) {
    final logistico = venta.estadoLogisticoObj;
    final documento = venta.estadoDocumentoObj;
    final pago =
        venta.tipoPago?.nombre ?? PoliticaPago.nombres[venta.politicaPago];
    final pedidoId = _pedidoDe(venta);
    // Con pedido, el cliente ya lo ve en el recorrido
    final estado = _esCliente && pedidoId == null
        ? EstadoCliente.deVenta(venta)
        : null;

    return PedidoDatos([
      if (estado != null)
        ('Entrega', EstadoEtiqueta(estado.texto, estado.color)),
      if (!_esCliente && logistico != null)
        ('Estado', EstadoEtiqueta(logistico.nombre, logistico.color)),
      if (!_esCliente && documento != null)
        ('Venta', EstadoEtiqueta(documento.nombre, documento.color)),
      (
        'Fecha',
        PedidoDatos.texto(
          DateFormat('dd/MM/yyyy').format(venta.fecha.toLocal()),
        ),
      ),
      if (pago != null) ('Pago', PedidoDatos.texto(pago)),
      if (!_esCliente && pedidoId != null)
        ('Pedido', PedidoDatos.texto('#$pedidoId')),
      if (!_esCliente && venta.entrega != null)
        ('Entrega', PedidoDatos.texto('#${venta.entrega!.id}')),
      if (!_esCliente) ...[
        if (venta.preventista != null)
          ('Preventista', PedidoDatos.texto(venta.preventista!)),
        if (venta.creador != null)
          ('Creado por', PedidoDatos.texto(venta.creador!)),
      ],
    ]);
  }

  /// La fecha pedida viene del pedido: una venta directa no la tiene.
  List<Widget> _buildEntrega(Venta venta) {
    final pedido = venta.proforma;
    final direccion = venta.direccionCliente;
    final fecha = pedido?.fechaEntregaSolicitada;
    final retiro = pedido?.tipoEntrega == 'PICKUP';
    if (fecha == null && direccion == null && !retiro) return const [];

    return [
      ResumenTitulo(retiro ? 'Retiro' : 'Entrega'),
      EntregaTarjeta(
        retiro: retiro,
        cuando: fecha == null
            ? null
            : PedidosFormatters.cuando(fecha, pedido?.horaEntregaSolicitada),
        direccion: direccion == null
            ? null
            : ClientAddress(
                direccion: direccion.direccion,
                observaciones: direccion.observaciones,
                ciudad: direccion.localidad?.nombre,
                latitud: direccion.latitud,
                longitud: direccion.longitud,
                esPrincipal: direccion.esPrincipal,
              ),
        enMapa: (latitud, longitud) => MapLocation(
          latitude: latitud,
          longitude: longitud,
          title: venta.cliente?.nombre ?? 'Entrega',
          subtitle: '${venta.id}',
          isSelected: false,
          razonSocial: venta.cliente?.razonSocial,
          telefono: venta.cliente?.telefono,
          ventaId: venta.id,
          markerColor: venta.estadoLogisticoColor,
          fotoPerfil: EntregaTarjeta.urlFoto(venta.cliente?.fotoPerfil),
        ),
      ),
    ];
  }
}
