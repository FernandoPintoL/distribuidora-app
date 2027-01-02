import 'package:flutter/material.dart';
import '../../../models/models.dart';
import '../../chofer/widgets/prestamo_piezas.dart';
import '../../cliente/widgets/home/home_estilo.dart';
import '../../pedidos/helpers/estado_cliente.dart';
import '../../pedidos/widgets/pedido_estado_etiqueta.dart';
import '../../reportes/widgets/reporte_ventas_piezas.dart' show montoTexto;
import '../../visitas/widgets/orden_piezas.dart';
import '../venta_detalle/cliente_avatar_widget.dart';
import 'venta_prestamos.dart';

/// Tarjeta de una venta en la lista.
class VentaCard extends StatelessWidget {
  final Venta venta;
  final VoidCallback onTap;

  /// Muestra de quién es la venta. Al propio cliente no le hace falta.
  final bool conCliente;

  const VentaCard(
    this.venta, {
    super.key,
    required this.onTap,
    required this.conCliente,
  });

  @override
  Widget build(BuildContext context) {
    final suave = HomeEstilo.textoSuave(context);
    final direccion = venta.direccionCliente;
    final chofer = venta.entrega?.chofer?.nombre;
    final creada = venta.creada;
    final estado = conCliente ? null : EstadoCliente.deVenta(venta);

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
              Text(
                '${conCliente ? 'Venta' : 'Compra'} #${venta.id}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                creada == null
                    ? diaRelativo(venta.fecha.toLocal())
                    : '${diaRelativo(creada)}, ${horaDe(creada)}',
                style: TextStyle(fontSize: 13, color: suave),
              ),
              if (conCliente && venta.cliente != null) ...[
                const SizedBox(height: 10),
                ClienteAvatarWidget(
                  clienteNombre: venta.cliente!.nombre,
                  clienteFotoPerfil: venta.cliente!.fotoPerfil,
                  clienteLocalidad: direccion?.localidad?.nombre,
                  clienteObservaciones: direccion?.observaciones,
                ),
              ],
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: _estados),
              if (estado?.ayuda case final ayuda? when !estado!.terminado) ...[
                const SizedBox(height: 8),
                Text(ayuda, style: const TextStyle(fontSize: 14, height: 1.4)),
              ],
              const SizedBox(height: 4),
              if (venta.tipoPago != null)
                PrestamoDato(Icons.payments_outlined, venta.tipoPago!.nombre),
              if (venta.entregaId != null)
                PrestamoDato(
                  Icons.local_shipping_outlined,
                  ['Entrega #${venta.entregaId}', ?chofer].join(' · '),
                ),
              if (venta.proformaId != null)
                PrestamoDato(
                  Icons.receipt_long_outlined,
                  '${conCliente ? 'Pedido' : 'Viene de tu pedido'} '
                  '#${venta.proformaId}',
                ),
              // Enlace directo a cada préstamo de la venta (solo personal)
              if (conCliente)
                for (final prestamo in venta.prestamos)
                  _EnlacePrestamo(prestamo),
              if (conCliente) ...[
                if (venta.ultimaConfirmacion?.confirmadoPorNombre
                    case final nombre?)
                  PrestamoDato(
                    Icons.how_to_reg_outlined,
                    'Entrega registrada por: $nombre',
                  ),
                if (venta.preventista != null)
                  PrestamoDato(
                    Icons.badge_outlined,
                    venta.preventista == venta.creador
                        ? 'Preventista y creador: ${venta.preventista}'
                        : 'Preventista: ${venta.preventista}',
                  ),
                if (venta.creador != null && venta.creador != venta.preventista)
                  PrestamoDato(
                    Icons.edit_outlined,
                    'Creado por: ${venta.creador}',
                  ),
              ],
              Divider(height: 20, color: HomeEstilo.borde(context)),
              Row(
                children: [
                  Text('Total', style: TextStyle(fontSize: 14, color: suave)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      montoTexto(venta.total),
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: venta.anulada
                            ? suave
                            : HomeEstilo.acento(context),
                        decoration: venta.anulada
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right, color: suave),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// De una anulada ya no importan el pago ni la entrega.
  List<Widget> get _estados {
    final documento = venta.estadoDocumentoObj;
    final logistico = venta.estadoLogisticoObj;
    final cliente = conCliente ? null : EstadoCliente.deVenta(venta);
    return [
      if (cliente != null) EstadoEtiqueta(cliente.texto, cliente.color),
      if (conCliente && documento != null)
        EstadoEtiqueta(documento.nombre, documento.color),
      if (!venta.anulada) ...[
        switch (venta.estadoPago.toUpperCase()) {
          'PAGADO' => const EstadoEtiqueta('Pagada', '#16A34A'),
          'PARCIAL' => const EstadoEtiqueta('Pago parcial', '#3B82F6'),
          _ => const EstadoEtiqueta('Sin pagar', '#F59E0B'),
        },
        if (conCliente && logistico != null)
          EstadoEtiqueta(logistico.nombre, logistico.color),
      ],
    ];
  }
}

/// "Préstamo #2 · Devuelto ›": abre el préstamo sin pasar por el detalle de la venta.
class _EnlacePrestamo extends StatefulWidget {
  final PrestamoDeVenta prestamo;

  const _EnlacePrestamo(this.prestamo);

  @override
  State<_EnlacePrestamo> createState() => _EnlacePrestamoState();
}

class _EnlacePrestamoState extends State<_EnlacePrestamo> {
  bool _abriendo = false;

  Future<void> _abrir() async {
    setState(() => _abriendo = true);
    await abrirPrestamoDeVenta(context, widget.prestamo);
    if (mounted) setState(() => _abriendo = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.prestamo;
    final acento = HomeEstilo.acento(context);
    final estado = p.devuelto
        ? 'Devuelto'
        : p.anulado
        ? 'Anulado'
        : 'Pendiente de devolución';

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: _abriendo ? null : _abrir,
      child: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          children: [
            Icon(Icons.inventory_2_outlined, size: 16, color: acento),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Préstamo #${p.id}${p.tipo == 'evento' ? ' (evento)' : ''} · $estado',
                style: TextStyle(
                  fontSize: 13,
                  color: acento,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            _abriendo
                ? SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: acento,
                    ),
                  )
                : Icon(Icons.open_in_new, size: 14, color: acento),
          ],
        ),
      ),
    );
  }
}
