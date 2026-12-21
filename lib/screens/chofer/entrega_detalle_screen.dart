import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_colors.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../widgets/chofer/productos_agrupados_widget.dart';
import '../../widgets/widgets.dart';
import '../cliente/widgets/home/filtro_chip.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../pedidos/widgets/entrega_piezas.dart' show BarraAccion;
import '../pedidos/widgets/pedido_piezas.dart' show PedidoTexto;
import '../pedidos/widgets/resumen_piezas.dart' show ResumenTitulo;
import '../products/widgets/catalogo_grilla.dart';
import 'entrega_detalle/confirmar_entrega_venta_screen.dart';
import 'entrega_detalle/widgets/entrega_resumen.dart';
import 'entrega_detalle/widgets/entrega_venta_card.dart';
import 'widgets/prestamo_piezas.dart' show avisarPrestamo;

/// Una entrega: a dónde va, lo cobrado, sus ventas y sus productos.
class EntregaDetalleScreen extends StatefulWidget {
  final int entregaId;

  const EntregaDetalleScreen({super.key, required this.entregaId});

  @override
  State<EntregaDetalleScreen> createState() => _EntregaDetalleScreenState();
}

/// Lo que se hace con la entrega según en qué paso está.
typedef _Paso = ({
  String boton,
  String pregunta,
  String detalle,
  String listo,
  Future<bool> Function() hacer,
});

class _EntregaDetalleScreenState extends State<EntregaDetalleScreen> {
  // Propias: el provider guarda solo la última que se abrió
  Entrega? _entrega;
  VentasEntrega? _ventas;
  String? _error;
  String? _errorVentas;

  bool _verProductos = false;
  bool _ocupado = false;

  /// Cambia al recargar, para que los productos se vuelvan a pedir.
  int _carga = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _cargar();
    });
  }

  Future<void> _cargar() async {
    final provider = context.read<EntregaProvider>();
    if (_error != null || _errorVentas != null) {
      setState(() => _error = _errorVentas = null);
    }
    final (bien, ventas) = await (
      provider.obtenerEntrega(widget.entregaId),
      provider.obtenerVentasResumidas(widget.entregaId),
    ).wait;
    if (!mounted) return;
    setState(() {
      if (bien) _entrega = provider.entregaActual;
      _ventas = ventas.data ?? _ventas;
      _error = bien ? null : provider.errorMessage ?? 'Intenta de nuevo';
      _errorVentas = ventas.success ? null : ventas.message;
      _carga++;
    });
    if (_entrega != null && (_error ?? _errorVentas) != null) {
      avisarPrestamo(context, 'No se pudo actualizar la entrega', error: true);
    }
  }

  _Paso? _pasoDe(Entrega entrega) {
    final provider = context.read<EntregaProvider>();
    final id = entrega.id;
    return switch (entrega.estado) {
      'PREPARACION_CARGA' || 'EN_CARGA' => (
        boton: 'Carga lista: salir a repartir',
        pregunta: '¿Ya está toda la carga en el vehículo?',
        detalle:
            'La entrega y sus ventas pasarán a "En tránsito" y se avisará a '
            'los clientes.',
        listo: 'Carga confirmada: ya puedes repartir',
        hacer: () => provider.confirmarCargoCompleto(id),
      ),
      'LISTO_PARA_ENTREGA' || 'ASIGNADA' => (
        boton: 'Salir a repartir',
        pregunta: '¿Sales a repartir?',
        detalle: 'La entrega y sus ventas pasarán a "En tránsito".',
        listo: 'Entrega iniciada',
        hacer: () => provider.iniciarRuta(
          id,
          latitud: entrega.latitudeDestino ?? 0,
          longitud: entrega.longitudeDestino ?? 0,
        ),
      ),
      'LLEGO' => (
        boton: 'Marcar como entregada',
        pregunta: '¿Entregaste toda la carga?',
        detalle: 'La entrega quedará como entregada.',
        listo: 'Entrega marcada como entregada',
        hacer: () => provider.marcarCargaEntregada(id),
      ),
      _ => null,
    };
  }

  Future<void> _dar(_Paso paso) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: Text(paso.pregunta),
        content: Text(paso.detalle),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogo),
            style: TextButton.styleFrom(
              foregroundColor: HomeEstilo.acento(dialogo),
            ),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogo, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryLight,
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (confirmado != true || !mounted) return;

    setState(() => _ocupado = true);
    final bien = await paso.hacer();
    if (!mounted) return;
    avisarPrestamo(
      context,
      bien
          ? paso.listo
          : context.read<EntregaProvider>().errorMessage ??
                'No se pudo completar. Intenta de nuevo',
      error: !bien,
    );
    if (bien) await _cargar();
    if (mounted) setState(() => _ocupado = false);
  }

  Future<void> _abrirVenta(Venta venta) async {
    await Navigator.pushNamed(context, '/venta-detalle', arguments: venta.id);
    // Ahí también se registran entregas
    if (mounted) await _cargar();
  }

  Future<void> _registrar(Entrega entrega, Venta venta) async {
    final registrada = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ConfirmarEntregaVentaScreen(entregaId: entrega.id, venta: venta),
      ),
    );
    if (registrada == true && mounted) await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final entrega = _entrega;
    final paso = entrega == null ? null : _pasoDe(entrega);

    return Scaffold(
      appBar: CustomGradientAppBar(title: 'Entrega #${widget.entregaId}'),
      body: entrega != null
          ? _buildDetalle(entrega)
          : _error != null
          ? CatalogoMensaje(
              icono: Icons.cloud_off_outlined,
              titulo: 'No se pudo cargar la entrega',
              detalle: _error,
              accion: 'Reintentar',
              onAccion: _cargar,
            )
          : Center(
              child: CircularProgressIndicator(
                color: HomeEstilo.acento(context),
              ),
            ),
      bottomNavigationBar: paso == null
          ? null
          : BarraAccion(
              texto: paso.boton,
              ocupado: _ocupado,
              onTap: () => _dar(paso),
            ),
    );
  }

  Widget _buildDetalle(Entrega entrega) {
    final cobros = _ventas?.cobros;

    return RefreshIndicator(
      onRefresh: _cargar,
      color: HomeEstilo.acento(context),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          EntregaResumen(entrega),
          if (cobros != null &&
              (entrega.enCamino || entrega.estado == 'ENTREGADO')) ...[
            const ResumenTitulo('Cobros'),
            EntregaCobros(cobros),
          ],
          const SizedBox(height: 24),
          Wrap(
            runSpacing: 8,
            children: [
              FiltroChip(
                nombre: 'Ventas',
                cantidad: '${entrega.ventasVigentes.length}',
                activo: !_verProductos,
                onTap: () => setState(() => _verProductos = false),
              ),
              FiltroChip(
                nombre: 'Productos',
                activo: _verProductos,
                onTap: () => setState(() => _verProductos = true),
              ),
            ],
          ),
          if (_verProductos) ...[
            const SizedBox(height: 14),
            ProductosAgrupadsWidget(
              key: ValueKey(_carga),
              entregaId: entrega.id,
            ),
          ] else
            ..._buildVentas(entrega),
        ],
      ),
    );
  }

  List<Widget> _buildVentas(Entrega entrega) {
    final ventas = _ventas?.ventas;
    if (ventas == null) {
      return [
        const SizedBox(height: 24),
        _errorVentas == null
            ? Center(
                child: CircularProgressIndicator(
                  color: HomeEstilo.acento(context),
                ),
              )
            : CatalogoMensaje(
                icono: Icons.cloud_off_outlined,
                titulo: 'No se pudieron cargar las ventas',
                detalle: _errorVentas,
                accion: 'Reintentar',
                onAccion: _cargar,
              ),
      ];
    }
    if (ventas.isEmpty) {
      return const [
        SizedBox(height: 14),
        PedidoTexto('Esta entrega no tiene ventas.'),
      ];
    }

    final atendidas = <Venta>[], faltan = <Venta>[], anuladas = <Venta>[];
    for (final venta in ventas) {
      (venta.anulada || venta.estadoLogisticoCodigo == 'ANULADA'
              ? anuladas
              : venta.atendida
              ? atendidas
              : faltan)
          .add(venta);
    }

    return [
      for (final (titulo, grupo) in [
        (entrega.enCamino ? 'Por entregar' : 'Sin entregar', faltan),
        ('Atendidas', atendidas),
        ('Anuladas', anuladas),
      ])
        if (grupo.isNotEmpty) ...[
          ResumenTitulo('$titulo (${grupo.length})', arriba: 16),
          for (final venta in grupo)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: EntregaVentaCard(
                venta,
                onTap: () => _abrirVenta(venta),
                onEntregar:
                    venta.estadoLogisticoCodigo == 'EN_TRANSITO' &&
                        !venta.anulada
                    ? () => _registrar(entrega, venta)
                    : null,
              ),
            ),
        ],
    ];
  }
}
