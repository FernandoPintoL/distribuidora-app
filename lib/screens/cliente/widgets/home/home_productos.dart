import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../config/app_colors.dart';
import '../../../../config/app_urls.dart';
import '../../../../models/models.dart';
import '../../../../providers/promociones_provider.dart';
import '../../../../providers/providers.dart';
import '../../../products/producto_detalle_screen.dart';
import '../../../products/widgets/control_carrito.dart';
import '../../../products/widgets/rangos_precio.dart';
import 'home_estilo.dart';

/// Productos del inicio en dos columnas. Con [productos] en null muestra la
/// carga.
class HomeProductos extends StatelessWidget {
  final List<Producto>? productos;

  const HomeProductos({super.key, required this.productos});

  @override
  Widget build(BuildContext context) {
    final lista = productos;
    final total = lista?.length ?? 4;

    Widget celda(int i) {
      if (i >= total) return const SizedBox.shrink();
      if (lista == null) return const _ProductoCargando();
      return HomeProductoCard(key: ValueKey(lista[i].id), producto: lista[i]);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: HomeEstilo.margen),
      child: Column(
        children: [
          for (var i = 0; i < total; i += 2)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
              child: HomeProductosFila(
                izquierda: celda(i),
                derecha: celda(i + 1),
              ),
            ),
        ],
      ),
    );
  }
}

/// Dos tarjetas lado a lado, del mismo alto sin fijarlo: así no se desbordan
/// con letra grande.
class HomeProductosFila extends StatelessWidget {
  final Widget izquierda;
  final Widget derecha;

  const HomeProductosFila({
    super.key,
    required this.izquierda,
    required this.derecha,
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: izquierda),
          const SizedBox(width: 12),
          Expanded(child: derecha),
        ],
      ),
    );
  }
}

class _ProductoCargando extends StatelessWidget {
  const _ProductoCargando();

  @override
  Widget build(BuildContext context) {
    Widget bloque(double ancho, double alto) => Container(
      width: ancho,
      height: alto,
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: HomeEstilo.fondoSuave(context),
        borderRadius: BorderRadius.circular(8),
      ),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          bloque(double.infinity, 120),
          bloque(110, 14),
          bloque(70, 16),
          bloque(double.infinity, 40),
        ],
      ),
    );
  }
}

/// Tarjeta de producto con precio, oferta y control del carrito.
class HomeProductoCard extends StatelessWidget {
  final Producto producto;

  /// SKU, stock, contenido del combo y subtotal: para quien arma pedidos.
  final bool conDatosInternos;

  const HomeProductoCard({
    super.key,
    required this.producto,
    this.conDatosInternos = false,
  });

  /// Precio que paga el cliente. Antes del carrito vale la promoción vigente si
  /// es menor; ya en el carrito manda el que calculó el servidor. Usa `watch`:
  /// llamar solo desde un build.
  static double precioVigente(BuildContext context, Producto producto) {
    final carrito = context.watch<CarritoProvider>();
    final promo = context.watch<PromocionesProvider>().precioPara(producto.id);
    final normal = producto.precioVentaFinal;
    final detalle = carrito.obtenerCantidadProducto(producto.id) > 0
        ? carrito.obtenerDetalleConRango(producto.id)
        : null;
    return detalle?.precioUnitario ??
        (promo != null && promo < normal ? promo : normal);
  }

  /// Foto principal con la dirección completa, o null si no tiene.
  static String? urlImagen(Producto producto) {
    final url = producto.imagenPrincipal?.url ?? '';
    if (url.isEmpty) return null;
    return url.startsWith('http') ? url : '${AppUrls.baseUrlWeb}$url';
  }

  @override
  Widget build(BuildContext context) {
    final carrito = context.watch<CarritoProvider>();
    final cantidad = carrito.obtenerCantidadProducto(producto.id);
    final precioNormal = producto.precioVentaFinal;
    final precio = precioVigente(context, producto);
    final enOferta = precio < precioNormal;

    return Material(
      color: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(HomeEstilo.radio),
        side: cantidad > 0
            ? const BorderSide(color: AppColors.secondary, width: 1.5)
            : BorderSide(color: HomeEstilo.borde(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ProductoDetalleScreen(producto: producto),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildImagen(context, enOferta),
              const SizedBox(height: 10),
              Text(
                producto.nombre,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  height: 1.25,
                ),
              ),
              if (conDatosInternos) _buildDatosInternos(context),
              const Spacer(),
              const SizedBox(height: 6),
              if (enOferta)
                Text(
                  'Bs ${precioNormal.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 12,
                    color: HomeEstilo.textoSuave(context),
                    decoration: TextDecoration.lineThrough,
                  ),
                ),
              Text(
                'Bs ${precio.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (cantidad > 0)
                RangoEnCarrito(
                  detalle: carrito.obtenerDetalleConRango(producto.id),
                ),
              if (conDatosInternos && cantidad > 0)
                Text(
                  'Subtotal Bs ${(cantidad * precio).toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              const SizedBox(height: 8),
              ControlCarrito(producto: producto),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDatosInternos(BuildContext context) {
    final sku = producto.sku ?? producto.codigo;
    final unidad = producto.unidadMedida?.nombre ?? '';
    final disponible = producto.cantidadDisponible.toInt();
    final componentes = producto.esCombo
        ? producto.comboItems ?? const <ComboItem>[]
        : const <ComboItem>[];
    final opcionales = componentes.where((i) => !i.esObligatorio).length;
    final contenido = [
      for (final item in componentes)
        if (item.esObligatorio)
          '${item.cantidad.toInt()} ${item.productoNombre ?? item.producto?.nombre ?? 'producto'}',
      if (opcionales > 0)
        opcionales == 1 ? '1 opcional' : '$opcionales opcionales',
    ];
    final gris = TextStyle(fontSize: 12, color: HomeEstilo.textoSuave(context));

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (sku.isNotEmpty)
            Text(
              'SKU: $sku',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: gris,
            ),
          Text(
            disponible > 0
                ? 'Disponible: $disponible $unidad'.trim()
                : 'Sin stock',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: disponible > 0
                  ? RangoEnCarrito.verde(context)
                  : Theme.of(context).colorScheme.error,
            ),
          ),
          if (contenido.isNotEmpty)
            Text(
              'Trae ${contenido.join(', ')}',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: gris,
            ),
        ],
      ),
    );
  }

  Widget _buildImagen(BuildContext context, bool enOferta) {
    final url = urlImagen(producto);
    final sinImagen = Container(
      color: HomeEstilo.fondoSuave(context),
      alignment: Alignment.center,
      child: Icon(
        Icons.inventory_2_outlined,
        size: 40,
        color: HomeEstilo.textoSuave(context),
      ),
    );

    return SizedBox(
      height: 120,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: url == null
                  ? sinImagen
                  : ColoredBox(
                      color: Colors.white,
                      child: CachedNetworkImage(
                        imageUrl: url,
                        fit: BoxFit.contain,
                        memCacheHeight: 360,
                        errorWidget: (_, _, _) => sinImagen,
                      ),
                    ),
            ),
          ),
          if (enOferta || producto.esCombo)
            Positioned(
              top: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: enOferta
                      ? AppColors.secondaryLight
                      : AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  enOferta ? 'Oferta' : 'Combo',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: enOferta ? AppColors.primaryDark : Colors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
