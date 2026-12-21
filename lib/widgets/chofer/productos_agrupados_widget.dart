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
                ],
              ),
            ),
            for (final producto in productos) ...[
              Divider(height: 1, color: borde),
              _buildProducto(producto),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildProducto(ProductoAgrupado producto) {
    final suave = TextStyle(
      fontSize: 13,
      color: HomeEstilo.textoSuave(context),
    );
    final abierto = _abiertos.contains(producto.productoId);
    final entregada = producto.cantidadEntregada;
    final devuelta = producto.cantidadNoEntregada;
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
                      if (entregada > 0)
                        PrestamoDato(
                          Icons.check_circle_outline,
                          '${cantidad(entregada)} entregadas',
                          color: RangoEnCarrito.verde(context),
                        ),
                      if (devuelta > 0)
                        PrestamoDato(
                          Icons.undo,
                          '${cantidad(devuelta)} no entregadas',
                          color: PedidoAviso.rojo(context),
                        ),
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
            if (abierto) ...[
              const SizedBox(height: 10),
              for (final venta in producto.ventas)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${venta.nombreCliente} · #${venta.ventaId}',
                          style: suave,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        cantidad(venta.cantidad),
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
