import 'package:flutter/material.dart';
import '../../../models/models.dart';
import '../../chofer/widgets/prestamo_piezas.dart';
import '../../cliente/widgets/credito_piezas.dart';
import '../../cliente/widgets/home/home_estilo.dart';
import '../../pedidos/widgets/pedido_estado_etiqueta.dart';
import '../../pedidos/widgets/pedido_piezas.dart';
import '../../reportes/widgets/reporte_ventas_piezas.dart' show montoTexto;

/// "28/11/2026"
String fechaCuenta(DateTime fecha) =>
    '${fecha.day.toString().padLeft(2, '0')}/'
    '${fecha.month.toString().padLeft(2, '0')}/${fecha.year}';

String _contar(int cantidad, String uno, String varios) =>
    '$cantidad ${cantidad == 1 ? uno : varios}';

/// Cuánto deben los clientes y cuánto de eso ya venció.
class CuentasResumen extends StatelessWidget {
  final ResumenCuentas resumen;

  const CuentasResumen(this.resumen, {super.key});

  @override
  Widget build(BuildContext context) {
    final gris = TextStyle(fontSize: 14, color: HomeEstilo.textoSuave(context));
    final rojo = PedidoAviso.rojo(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Por cobrar', style: gris),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              montoTexto(resumen.monto),
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: HomeEstilo.acento(context),
              ),
            ),
          ),
          Text(
            '${_contar(resumen.porCobrar, 'cuenta', 'cuentas')} de '
            '${_contar(resumen.clientes, 'cliente', 'clientes')}',
            style: gris,
          ),
          if (resumen.vencidas > 0) ...[
            Divider(height: 24, color: HomeEstilo.borde(context)),
            Row(
              children: [
                Icon(Icons.warning_amber_rounded, size: 20, color: rojo),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _contar(resumen.vencidas, 'vencida', 'vencidas'),
                    style: gris,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  montoTexto(resumen.montoVencido),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: rojo,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Cómo está la cuenta: vencida, por pagar, pagada o anulada.
class CuentaEstado extends StatelessWidget {
  final CuentaPorCobrar cuenta;

  const CuentaEstado(this.cuenta, {super.key});

  @override
  Widget build(BuildContext context) {
    final (nombre, color) = switch (cuenta) {
      _ when cuenta.anulada => ('Anulada', '#64748B'),
      _ when !cuenta.debe => ('Pagada', '#16A34A'),
      _ when cuenta.vencida => (
        'Vencida hace ${_contar(cuenta.diasVencido!, 'día', 'días')}',
        '#EF4444',
      ),
      _ => ('Por pagar', '#F59E0B'),
    };
    return EstadoEtiqueta(nombre, color);
  }
}

/// Total, pagado y lo que falta, con el avance si ya pagó una parte.
class CuentaMontos extends StatelessWidget {
  final CuentaPorCobrar cuenta;

  const CuentaMontos(this.cuenta, {super.key});

  @override
  Widget build(BuildContext context) {
    final aMedias = cuenta.debe && cuenta.montoPagado > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: CreditoMonto('Total', montoTexto(cuenta.montoOriginal)),
            ),
            if (!cuenta.anulada) ...[
              const SizedBox(width: 12),
              Expanded(
                child: CreditoMonto('Pagado', montoTexto(cuenta.montoPagado)),
              ),
            ],
            if (cuenta.debe) ...[
              const SizedBox(width: 12),
              Expanded(
                child: CreditoMonto('Falta', montoTexto(cuenta.saldoPendiente)),
              ),
            ],
          ],
        ),
        if (aMedias) ...[
          const SizedBox(height: 10),
          LinearProgressIndicator(
            value: cuenta.avance,
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
            backgroundColor: HomeEstilo.fondoSuave(context),
            color: const Color(0xFF16A34A),
            semanticsLabel: 'Pagado',
          ),
          const SizedBox(height: 4),
          Text(
            '${(cuenta.avance * 100).floor()}% pagado',
            style: TextStyle(
              fontSize: 13,
              color: HomeEstilo.textoSuave(context),
            ),
          ),
        ],
      ],
    );
  }
}

/// Cuándo vence, en rojo si ya pasó.
class CuentaVencimiento extends StatelessWidget {
  final CuentaPorCobrar cuenta;

  const CuentaVencimiento(this.cuenta, {super.key});

  @override
  Widget build(BuildContext context) {
    final vence = cuenta.fechaVencimiento;
    return PrestamoDato(
      Icons.event_outlined,
      vence == null
          ? 'Sin fecha de vencimiento'
          : '${cuenta.vencida ? 'Venció' : 'Vence'} el ${fechaCuenta(vence)}',
      color: cuenta.vencida ? PedidoAviso.rojo(context) : null,
    );
  }
}

/// Una cuenta de la lista; al tocarla se ven sus pagos.
class CuentaCard extends StatelessWidget {
  final CuentaPorCobrar cuenta;
  final VoidCallback onTap;

  const CuentaCard(this.cuenta, {super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final registro = cuenta.createdAt;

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
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  Text(
                    cuenta.cliente?.nombre ?? 'Sin cliente',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  CuentaEstado(cuenta),
                ],
              ),
              const SizedBox(height: 2),
              PrestamoDato(Icons.receipt_long_outlined, cuenta.nombre),
              if (cuenta.debe) CuentaVencimiento(cuenta),
              if (registro != null)
                PrestamoDato(
                  Icons.history,
                  'Cuenta #${cuenta.id} · ${fechaCuenta(registro)}',
                ),
              const SizedBox(height: 10),
              CuentaMontos(cuenta),
            ],
          ),
        ),
      ),
    );
  }
}
