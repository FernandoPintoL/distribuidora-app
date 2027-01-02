import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/api_response.dart';
import '../../models/producto_agrupado.dart';
import '../../providers/entrega_provider.dart';
import '../../screens/chofer/widgets/prestamo_piezas.dart';
import '../../screens/cliente/widgets/home/home_estilo.dart';
import '../../screens/pedidos/widgets/pedido_piezas.dart';
import '../../screens/products/widgets/catalogo_grilla.dart';
import '../../screens/products/widgets/rangos_precio.dart';
import '../../screens/reportes/widgets/reporte_ventas_piezas.dart'
    show montoTexto;
import '../../screens/visitas/widgets/orden_piezas.dart' show AvanceVisitas;

/// Los productos de toda la entrega, sumados. Al tocar uno se ve a qué
/// clientes va.
class ProductosAgrupadsWidget extends StatefulWidget {
  final int entregaId;

  const ProductosAgrupadsWidget({super.key, required this.entregaId});

  @override
  State<ProductosAgrupadsWidget> createState() =>
      _ProductosAgrupadsWidgetState();
}

class _ProductosAgrupadsWidgetState extends State<ProductosAgrupadsWidget> {
  final _abiertos = <int>{};
  late Future<ApiResponse<ProductosAgrupados>> _pedido = _pedir();

  Future<ApiResponse<ProductosAgrupados>> _pedir() => context
      .read<EntregaProvider>()
      .obtenerProductosAgrupados(widget.entregaId);

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _pedido,
    builder: (context, respuesta) {
      if (respuesta.connectionState != ConnectionState.done) {
        return Padding(
          padding: const EdgeInsets.all(32),
          child: Center(
            child: CircularProgressIndicator(color: HomeEstilo.acento(context)),
          ),
        );
      }
      final datos = respuesta.data?.data;
      if (datos == null) {
        return CatalogoMensaje(
          icono: Icons.cloud_off_outlined,
          titulo: 'No se pudieron cargar los productos',
          detalle: respuesta.data?.message,
          accion: 'Reintentar',
          onAccion: () => setState(() => _pedido = _pedir()),
        );
      }
      return datos.productos.isEmpty
          ? const PedidoTexto('Esta entrega no tiene productos.')
          : _buildProductos(datos);
    },
  );

  Widget _buildProductos(ProductosAgrupados datos) {
    final productos = datos.productos;
    final borde = HomeEstilo.borde(context);
    final total = productos.fold(
      0.0,
      (suma, producto) => suma + (double.tryParse(producto.subtotal) ?? 0),
    );

    final entregadas = productos.fold(
      0.0,
      (suma, producto) => suma + producto.cantidadEntregada,
    );
    final noEntregadas = productos.fold(
      0.0,
      (suma, producto) => suma + producto.cantidadNoEntregada,
    );
    // Antes de la primera visita no hay nada que contar
    final empezo = entregadas + noEntregadas > 0;

    return Container(
      decoration: HomeEstilo.tarjeta(context),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${PedidoLinea.cantidadTexto(datos.cantidadTotal)} unidades',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: HomeEstilo.acento(context),
                    ),
                  ),
                  Text(
                    '${productos.length == 1 ? '1 producto' : '${productos.length} productos'}'
                    ' · ${montoTexto(total)}',
                    style: TextStyle(
                      fontSize: 13,
                      color: HomeEstilo.textoSuave(context),
                    ),
                  ),
                  if (empezo) ...[
                    const SizedBox(height: 10),
                    _buildAvance(
                      entregadas,
                      noEntregadas,
                      datos.cantidadTotal,
                      letra: 15,
                    ),
                  ],
                ],
              ),
            ),
            for (final producto in productos) ...[
              Divider(height: 1, color: borde),
              _buildProducto(producto, empezo: empezo),
            ],
          ],
        ),
      ),
    );
  }

  /// "12 de 23 entregadas", con su barra, lo que falta y lo no entregado.
  Widget _buildAvance(
    double entregadas,
    double noEntregadas,
    double total, {
    double letra = 13,
  }) {
    String cantidad(double valor) => PedidoLinea.cantidadTexto(valor);
    final faltan = total - entregadas - noEntregadas;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          children: [
            Text(
              '${cantidad(entregadas)} de ${cantidad(total)} entregadas',
              style: TextStyle(
                fontSize: letra,
                fontWeight: FontWeight.w700,
                color: entregadas > 0 ? RangoEnCarrito.verde(context) : null,
              ),
            ),
            if (faltan > 0)
              Text(
                faltan == 1 ? 'Falta 1' : 'Faltan ${cantidad(faltan)}',
                style: TextStyle(
                  fontSize: letra,
                  fontWeight: FontWeight.w600,
                  color: PrestamoCuenta.naranja(context),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        AvanceVisitas(hechas: entregadas.floor(), total: total.ceil()),
        if (noEntregadas > 0)
          PrestamoDato(
            Icons.undo,
            '${cantidad(noEntregadas)} no entregadas',
            color: PedidoAviso.rojo(context),
          ),
      ],
    );
  }

  /// Qué pasó con el producto en la visita a un cliente.
  Widget _buildEstado(VentaProducto venta) {
    final (icono, color, lectura) = switch (venta.estadoEntrega) {
      'ENTREGADO' => (
        Icons.check_circle,
        RangoEnCarrito.verde(context),
        'Entregado',
      ),
      'PARCIAL' => (
        Icons.remove_circle,
        PrestamoCuenta.naranja(context),
        'Entregado en parte',
      ),
      'NO_ENTREGADO' => (
        Icons.cancel,
        PedidoAviso.rojo(context),
        'No entregado',
      ),
      'POR_REVISAR' => (
        Icons.error,
        PrestamoCuenta.naranja(context),
        'Por revisar',
      ),
      _ => (Icons.schedule, HomeEstilo.textoSuave(context), 'Falta entregar'),
    };
    return Icon(icono, size: 18, color: color, semanticLabel: lectura);
  }

  Widget _buildProducto(ProductoAgrupado producto, {required bool empezo}) {
    final suave = TextStyle(
      fontSize: 13,
      color: HomeEstilo.textoSuave(context),
    );
    final abierto = _abiertos.contains(producto.productoId);
    String cantidad(double valor) => PedidoLinea.cantidadTexto(valor);

    return InkWell(
      onTap: () => setState(
        () => abierto
            ? _abiertos.remove(producto.productoId)
            : _abiertos.add(producto.productoId),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  constraints: const BoxConstraints(minWidth: 48),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: HomeEstilo.acento(context).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    cantidad(producto.cantidadTotal),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: HomeEstilo.acento(context),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        producto.nombreProducto,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          producto.unidadMedida,
                          montoTexto(producto.precioUnitario),
                        ].join(' · '),
                        style: suave,
                      ),
                      if (producto.codigoProducto.isNotEmpty)
                        Text('Código ${producto.codigoProducto}', style: suave),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      montoTexto(double.tryParse(producto.subtotal) ?? 0),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Icon(
                      abierto ? Icons.expand_less : Icons.expand_more,
                      color: suave.color,
                    ),
                  ],
                ),
              ],
            ),
            if (empezo) ...[
              const SizedBox(height: 10),
              _buildAvance(
                producto.cantidadEntregada,
                producto.cantidadNoEntregada,
                producto.cantidadTotal,
              ),
            ],
            if (abierto) ...[
              const SizedBox(height: 10),
              for (final venta in producto.ventas)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      if (empezo) ...[
                        _buildEstado(venta),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: Text(
                          '${venta.nombreCliente} · #${venta.ventaId}',
                          style: suave,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        venta.estadoEntrega == 'PARCIAL'
                            ? '${cantidad(venta.cantidadEntregada)} de ${cantidad(venta.cantidad)}'
                            : cantidad(venta.cantidad),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
