import 'package:flutter/material.dart';
import '../../../../config/app_colors.dart';
import '../../../../models/models.dart';
import '../../../../services/print_service.dart';
import '../../../../utils/phone_utils.dart';
import '../../../../widgets/splash_carga.dart';
import '../../../cliente/widgets/home/home_estilo.dart';
import '../../../pedidos/widgets/pedido_estado_etiqueta.dart';
import '../../../pedidos/widgets/pedido_piezas.dart';
import '../../../products/widgets/rangos_precio.dart';
import '../../../reportes/widgets/reporte_ventas_piezas.dart' show montoTexto;
import '../../../ventas/venta_detalle/confirmacion_tarjeta.dart';
import '../../entregas_asignadas/widgets/entrega_ayudas.dart';
import '../../widgets/prestamo_piezas.dart';
import 'entrega_resumen.dart';

/// Una venta de la entrega: a quién, dónde, cuánto y cómo fue la visita.
class EntregaVentaCard extends StatelessWidget {
  final int entregaId;
  final Venta venta;

  /// Su lugar en el orden y a cuánto queda, si se ordenó por cercanía.
  final ({int numero, String distancia})? cercania;

  /// Abre el detalle.
  final VoidCallback onTap;

  /// null = no se puede registrar la entrega.
  final VoidCallback? onEntregar;

  const EntregaVentaCard(
    this.venta, {
    super.key,
    required this.entregaId,
    this.cercania,
    required this.onTap,
    required this.onEntregar,
  });

  Future<void> _descargarNota(BuildContext context) async {
    var bien = false;
    try {
      bien = await SplashCarga.mientras(
        context,
        'Descargando la nota de venta…',
        PrintService().downloadDocument(
          documentoId: venta.id,
          documentType: PrintDocumentType.venta,
          format: PrintFormat.ticket58,
        ),
      );
    } catch (e) {
      debugPrint('❌ Error al descargar la nota ${venta.id}: $e');
    }
    if (!context.mounted) return;
    avisarPrestamo(
      context,
      bien ? 'Nota de venta descargada' : 'No se pudo descargar la nota',
      error: !bien,
    );
  }

  @override
  Widget build(BuildContext context) {
    final acento = HomeEstilo.acento(context);
    final cliente = venta.cliente;
    final telefono = cliente?.telefono?.trim() ?? '';
    final direccion = venta.direccionCliente;
    final localidad =
        cliente?.localidad?.nombre ?? direccion?.localidad?.nombre;
    final referencia = direccion?.observaciones?.trim() ?? '';
    final unidades = venta.detalles.fold(0.0, (suma, d) => suma + d.cantidad);
    final visita = venta.ultimaConfirmacion;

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
              if (cercania case (:final numero, :final distancia)) ...[
                _Orden(numero, distancia),
                const SizedBox(height: 12),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PrestamoFoto(
                    nombre: cliente?.nombre ?? '?',
                    foto: cliente?.fotoPerfil,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cliente?.nombre ?? 'Cliente sin nombre',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          ['#${venta.id}', ?localidad].join(' · '),
                          style: TextStyle(
                            fontSize: 13,
                            color: HomeEstilo.textoSuave(context),
                          ),
                        ),
                        const SizedBox(height: 6),
                        venta.anulada
                            ? const EstadoEtiqueta('Anulada', '#EF4444')
                            : EstadoEtiqueta(
                                venta.estadoLogistico,
                                venta.estadoLogisticoColor,
                              ),
                      ],
                    ),
                  ),
                ],
              ),
              if (referencia.isNotEmpty) ...[
                const SizedBox(height: 4),
                PrestamoDato(
                  Icons.pin_drop_outlined,
                  referencia,
                  color: PrestamoCuenta.naranja(context),
                  lineas: 3,
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                children: [
                  if (unidades > 0)
                    Text(
                      unidades == 1
                          ? '1 unidad'
                          : '${PedidoLinea.cantidadTexto(unidades)} unidades',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: acento,
                      ),
                    ),
                  Text(
                    montoTexto(venta.total),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              if (visita != null) _Visita(visita),
              if (visita?.confirmadoPorNombre case final nombre?)
                PrestamoDato(Icons.how_to_reg_outlined, 'Registrada por $nombre'),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  for (final (icono, nombre, accion) in [
                    if (telefono.isNotEmpty) ...[
                      (
                        Icons.phone_outlined,
                        'Llamar',
                        () => PhoneUtils.llamarCliente(context, telefono),
                      ),
                      (
                        Icons.chat_outlined,
                        'WhatsApp',
                        () => PhoneUtils.enviarWhatsApp(context, telefono),
                      ),
                    ],
                    if (venta.tieneMapa)
                      (
                        Icons.map_outlined,
                        'Ver en el mapa',
                        () => verVentasEnMapa(context, entregaId, [venta]),
                      ),
                    (
                      Icons.download_outlined,
                      'Descargar nota',
                      () => _descargarNota(context),
                    ),
                  ])
                    IconButton(
                      onPressed: accion,
                      tooltip: nombre,
                      icon: Icon(icono, color: acento),
                    ),
                ],
              ),
              if (onEntregar != null) ...[
                const SizedBox(height: 6),
                FilledButton.icon(
                  onPressed: onEntregar,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    backgroundColor: AppColors.primaryLight,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text(
                    'Registrar entrega',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// El número de orden, bien a la vista, y la distancia.
class _Orden extends StatelessWidget {
  final int numero;
  final String distancia;

  const _Orden(this.numero, this.distancia);

  @override
  Widget build(BuildContext context) {
    final acento = HomeEstilo.acento(context);
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: acento.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: acento,
            child: Text(
              '$numero',
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: oscuro ? AppColors.primaryDark : Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  distancia,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: acento,
                  ),
                ),
                Text(
                  'En línea recta',
                  style: TextStyle(
                    fontSize: 12,
                    color: HomeEstilo.textoSuave(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Cómo terminó la última visita y qué se cobró.
class _Visita extends StatelessWidget {
  final EntregaVentaConfirmacion visita;

  const _Visita(this.visita);

  @override
  Widget build(BuildContext context) {
    final (nombre, hex) = ConfirmacionTarjeta.resultadoDe(visita);
    final huboCobro = const {
      'COMPLETA',
      'DEVOLUCION_PARCIAL',
    }.contains(visita.tipoConfirmacion.toUpperCase());

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: EstadoEtiqueta.colorDe(hex).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          EstadoEtiqueta(nombre, hex),
          if (huboCobro) ...[
            for (final pago in visita.desglosePageos)
              if (pago.monto > 0)
                _monto(
                  pago.tipoPagoNombre,
                  pago.monto,
                  pago.tipoPagoNombre.toUpperCase().contains('EFECTIVO')
                      ? RangoEnCarrito.verde(context)
                      : EntregaCobros.azul(context),
                ),
            if (visita.montoPendiente > 0)
              _monto(
                'Pendiente',
                visita.montoPendiente,
                PrestamoCuenta.naranja(context),
              ),
          ],
        ],
      ),
    );
  }

  Widget _monto(String nombre, double monto, Color color) => Text(
    '$nombre ${montoTexto(monto)}',
    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color),
  );
}
