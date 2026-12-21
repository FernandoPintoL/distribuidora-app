import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../models/models.dart';
import '../../chofer/widgets/prestamo_piezas.dart';
import '../../cliente/widgets/home/home_estilo.dart';
import '../../pedidos/widgets/pedido_estado_etiqueta.dart';
import '../../pedidos/widgets/pedido_piezas.dart';
import '../../visitas/widgets/orden_piezas.dart';

final _entero = NumberFormat('#,##0.##', 'es');
final _monto = NumberFormat('#,##0.00', 'es');

/// "1.234"
String unidadesTexto(double cantidad) => _entero.format(cantidad);

/// "Bs 1.234,50"
String montoTexto(double monto) => 'Bs ${_monto.format(monto)}';

String _contar(double cantidad) =>
    '${unidadesTexto(cantidad)} ${cantidad == 1 ? 'unidad' : 'unidades'}';

/// Lo principal son las unidades; el dinero acompaña.
class ReporteResumen extends StatelessWidget {
  final ReporteVentas reporte;

  const ReporteResumen(this.reporte, {super.key});

  @override
  Widget build(BuildContext context) {
    final gris = HomeEstilo.textoSuave(context);
    final productos = reporte.productosDistintos;

    Widget fila(String nombre, String valor, {double letra = 14}) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Text(nombre, style: TextStyle(fontSize: 14, color: gris)),
          const SizedBox(width: 8),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                valor,
                style: TextStyle(fontSize: letra, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _contar(reporte.unidades),
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: HomeEstilo.acento(context),
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            [
              productos == 1
                  ? 'de 1 producto distinto'
                  : 'de $productos productos distintos',
              if (reporte.unidadesEnCombos > 0)
                '${unidadesTexto(reporte.unidadesEnCombos)} en combos',
            ].join(' · '),
            style: TextStyle(fontSize: 14, color: gris),
          ),
          Divider(height: 24, color: HomeEstilo.borde(context)),
          fila('Monto vendido', montoTexto(reporte.monto), letra: 17),
          fila('Precio promedio', montoTexto(reporte.precioPromedio)),
        ],
      ),
    );
  }
}

/// Cuánto se vendió de un producto.
class ReporteProductoCard extends StatelessWidget {
  final ProductoVendido producto;

  /// Las unidades de todo el reporte, para saber qué parte es.
  final double totalUnidades;

  const ReporteProductoCard(
    this.producto, {
    super.key,
    required this.totalUnidades,
  });

  @override
  Widget build(BuildContext context) {
    final acento = HomeEstilo.acento(context);
    final suave = TextStyle(
      fontSize: 13,
      color: HomeEstilo.textoSuave(context),
    );
    final parte = totalUnidades == 0 ? 0.0 : producto.unidades / totalUnidades;
    final codigo = producto.codigo ?? '';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      producto.nombre,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (codigo.isNotEmpty) Text(codigo, style: suave),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    unidadesTexto(producto.unidades),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: acento,
                    ),
                  ),
                  Text(
                    producto.unidades == 1 ? 'unidad' : 'unidades',
                    style: suave,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: parte.clamp(0, 1).toDouble(),
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
            backgroundColor: HomeEstilo.fondoSuave(context),
            color: acento,
          ),
          const SizedBox(height: 8),
          Text(
            [
              '${(parte * 100).toStringAsFixed(1).replaceAll('.', ',')}% del total',
              if (producto.unidadesEnCombos > 0)
                '${unidadesTexto(producto.unidadesEnCombos)} en combos',
            ].join(' · '),
            style: suave,
          ),
          const SizedBox(height: 2),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: montoTexto(producto.monto),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                TextSpan(text: ' · ${montoTexto(producto.precioPromedio)} c/u'),
              ],
            ),
            style: suave,
          ),
        ],
      ),
    );
  }
}

/// Una venta del reporte; al tocarla se abre.
class ReporteVentaCard extends StatelessWidget {
  final String cliente;
  final String numero;
  final DateTime? fecha;
  final double total;
  final Widget estado;
  final List<Widget> datos;
  final VoidCallback onTap;

  const ReporteVentaCard._({
    super.key,
    required this.cliente,
    required this.numero,
    required this.fecha,
    required this.total,
    required this.estado,
    required this.datos,
    required this.onTap,
  });

  ReporteVentaCard.vendida(
    VentaReportada venta, {
    Key? key,
    required bool conPreventista,
    required VoidCallback onTap,
  }) : this._(
         key: key,
         cliente: venta.cliente,
         numero: venta.numero,
         fecha: venta.fecha,
         total: venta.total,
         estado: EstadoEtiqueta(
           venta.estadoEntrega,
           venta.colorEntrega ?? '#6B7280',
         ),
         datos: [
           if (conPreventista && venta.preventista != null)
             PrestamoDato(Icons.badge_outlined, venta.preventista!),
         ],
         onTap: onTap,
       );

  ReporteVentaCard.sinEntregar(
    VentaSinEntregar venta, {
    Key? key,
    required bool conPreventista,
    required VoidCallback onTap,
  }) : this._(
         key: key,
         cliente: venta.cliente,
         numero: venta.numero,
         fecha: venta.cuando,
         total: venta.total,
         estado: EstadoEtiqueta(venta.tipo, '#DC2626'),
         datos: [
           PrestamoDato(Icons.inventory_2_outlined, _contar(venta.unidades)),
           if ((venta.motivo ?? '').isNotEmpty)
             PrestamoDato(Icons.info_outline, venta.motivo!),
           if (venta.chofer != null)
             PrestamoDato(Icons.local_shipping_outlined, venta.chofer!),
           if (conPreventista && venta.preventista != null)
             PrestamoDato(Icons.badge_outlined, venta.preventista!),
         ],
         onTap: onTap,
       );

  @override
  Widget build(BuildContext context) {
    final suave = TextStyle(
      fontSize: 13,
      color: HomeEstilo.textoSuave(context),
    );
    final cuando = fecha;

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
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                cliente,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(numero, style: suave),
              if (cuando != null)
                Text('${diaRelativo(cuando)}, ${horaDe(cuando)}', style: suave),
              ...datos,
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: estado,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    montoTexto(total),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cuánto quedó sin entregar, y por qué no está en lo vendido.
class ReporteSinEntregarAviso extends StatelessWidget {
  final ReporteVentas reporte;

  const ReporteSinEntregarAviso(this.reporte, {super.key});

  @override
  Widget build(BuildContext context) => PedidoAviso(
    icono: Icons.cancel_outlined,
    titulo:
        '${_contar(reporte.unidadesSinEntregar)} · '
        '${montoTexto(reporte.montoSinEntregar)}',
    texto:
        'El chofer no pudo entregarlas. Las que se anularon no cuentan en lo '
        'vendido.',
    color: PedidoAviso.rojo(context),
  );
}
