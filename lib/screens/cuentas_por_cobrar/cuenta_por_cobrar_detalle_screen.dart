import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../widgets/widgets.dart';
import '../chofer/widgets/prestamo_piezas.dart';
import '../cliente/credito_cliente_screen.dart';
import '../cliente/widgets/credito_piezas.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../pedidos/widgets/entrega_piezas.dart' show BotonSuave;
import '../pedidos/widgets/resumen_piezas.dart';
import '../products/widgets/catalogo_grilla.dart';
import '../reportes/widgets/reporte_ventas_piezas.dart' show montoTexto;
import 'widgets/cuenta_piezas.dart';

/// Una deuda de un cliente y sus pagos.
class CuentaPorCobrarDetalleScreen extends StatefulWidget {
  final int cuentaId;

  const CuentaPorCobrarDetalleScreen({super.key, required this.cuentaId});

  @override
  State<CuentaPorCobrarDetalleScreen> createState() =>
      _CuentaPorCobrarDetalleScreenState();
}

class _CuentaPorCobrarDetalleScreenState
    extends State<CuentaPorCobrarDetalleScreen> {
  CuentaPorCobrar? _cuenta;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final respuesta = await context
        .read<CuentasPorCobrarProvider>()
        .obtenerCuenta(widget.cuentaId);
    if (!mounted) return;
    final cuenta = respuesta.success ? respuesta.data : null;
    if (cuenta == null && _cuenta != null) {
      avisarPrestamo(
        context,
        'No se pudo actualizar. ${respuesta.message}',
        error: true,
      );
      return;
    }
    setState(() {
      _cuenta = cuenta;
      _error = cuenta == null ? respuesta.message : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cuenta = _cuenta;
    final acento = HomeEstilo.acento(context);

    return Scaffold(
      appBar: CustomGradientAppBar(title: 'Cuenta #${widget.cuentaId}'),
      body: cuenta != null
          ? RefreshIndicator(
              onRefresh: _cargar,
              color: acento,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  16,
                  16,
                  16,
                  16 + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  _buildCuenta(context, cuenta),
                  ResumenTitulo('Pagos (${cuenta.pagos.length})'),
                  _buildPagos(context, cuenta.pagos),
                ],
              ),
            )
          : _error != null
          ? CatalogoMensaje(
              icono: Icons.cloud_off_outlined,
              titulo: 'No se pudo cargar la cuenta',
              detalle: _error,
              accion: 'Reintentar',
              onAccion: () {
                setState(() => _error = null);
                _cargar();
              },
            )
          : Center(child: CircularProgressIndicator(color: acento)),
    );
  }

  Widget _buildCuenta(BuildContext context, CuentaPorCobrar cuenta) {
    final registro = cuenta.createdAt;
    final notas = cuenta.observaciones?.trim() ?? '';
    final venta = cuenta.venta;
    final cliente = cuenta.cliente;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            cliente?.nombre ?? 'Sin cliente',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerLeft, child: CuentaEstado(cuenta)),
          if (cuenta.debe) ...[
            const SizedBox(height: 12),
            Text(
              'Debe',
              style: TextStyle(
                fontSize: 14,
                color: HomeEstilo.textoSuave(context),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                montoTexto(cuenta.saldoPendiente),
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: HomeEstilo.acento(context),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          CuentaMontos(cuenta),
          Divider(height: 24, color: HomeEstilo.borde(context)),
          PrestamoDato(Icons.receipt_long_outlined, cuenta.nombre),
          CuentaVencimiento(cuenta),
          if (registro != null)
            PrestamoDato(
              Icons.history,
              'Registrada el ${fechaCuenta(registro)}',
            ),
          if (notas.isNotEmpty)
            PrestamoDato(Icons.notes_outlined, notas, lineas: 6),
          const SizedBox(height: 14),
          if (venta != null)
            BotonSuave(
              Icons.shopping_bag_outlined,
              'Ver la venta',
              onTap: () => Navigator.pushNamed(
                context,
                '/venta-detalle',
                arguments: venta.id,
              ),
            ),
          if (venta != null && cliente != null) const SizedBox(height: 8),
          if (cliente != null)
            BotonSuave(
              Icons.account_balance_wallet_outlined,
              'Todo el crédito del cliente',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CreditoClienteScreen(
                    clienteId: cuenta.clienteId,
                    clienteNombre: cliente.nombre,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPagos(BuildContext context, List<Pago> pagos) {
    if (pagos.isEmpty) {
      return Text(
        'Aún no hay pagos',
        style: TextStyle(fontSize: 14, color: HomeEstilo.textoSuave(context)),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        children: [
          for (final pago in pagos)
            CreditoPago(
              fecha: pago.fechaPago == null
                  ? 'Pago #${pago.id}'
                  : fechaCuenta(pago.fechaPago!),
              detalle: _detalle(pago),
              monto: montoTexto(pago.monto),
              anulado: pago.estado.toUpperCase() == 'ANULADO',
            ),
        ],
      ),
    );
  }

  static String _detalle(Pago pago) {
    String? con(String nombre, String? valor) =>
        (valor ?? '').trim().isEmpty ? null : '$nombre ${valor!.trim()}';
    final notas = pago.observaciones?.trim() ?? '';

    return [
      [
        ?pago.tipoPagoNombre,
        ?con('Recibo', pago.numeroRecibo),
        ?con('Transferencia', pago.numeroTransferencia),
        ?con('Cheque', pago.numeroCheque),
        ?con('Registró', pago.usuarioNombre),
        if (pago.estado.toUpperCase() == 'ANULADO') 'Anulado',
      ].join(' · '),
      if (notas.isNotEmpty) notas,
    ].join('\n');
  }
}
