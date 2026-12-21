import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../config/app_colors.dart';
import '../../../providers/providers.dart';
import '../../../utils/navegacion_carrito.dart';
import '../../cliente/widgets/home/home_estilo.dart';
import '../../cliente/widgets/home/home_productos.dart';

/// Catálogo en dos columnas, con carga continua al llegar al final.
class CatalogoGrilla extends StatelessWidget {
  final ProductProvider productProvider;
  final ScrollController scrollController;
  final Future<void> Function() onRefresh;
  final VoidCallback onCargarMas;

  /// SKU, stock y subtotal en cada tarjeta (para el personal).
  final bool conDatosInternos;

  const CatalogoGrilla({
    super.key,
    required this.productProvider,
    required this.scrollController,
    required this.onRefresh,
    required this.onCargarMas,
    this.conDatosInternos = false,
  });

  @override
  Widget build(BuildContext context) {
    final productos = productProvider.products;
    final filas = (productos.length + 1) ~/ 2;

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.builder(
        controller: scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        itemCount: filas + (productProvider.hasMorePages ? 1 : 0),
        itemBuilder: (context, i) {
          if (i == filas) return _buildPie(context);
          final derecha = i * 2 + 1;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: HomeProductosFila(
              izquierda: HomeProductoCard(
                producto: productos[i * 2],
                conDatosInternos: conDatosInternos,
              ),
              derecha: derecha < productos.length
                  ? HomeProductoCard(
                      producto: productos[derecha],
                      conDatosInternos: conDatosInternos,
                    )
                  : const SizedBox.shrink(),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPie(BuildContext context) {
    final acento = HomeEstilo.acento(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: productProvider.errorMessage != null
            ? TextButton.icon(
                onPressed: onCargarMas,
                style: TextButton.styleFrom(foregroundColor: acento),
                icon: const Icon(Icons.refresh),
                label: const Text('No se pudo cargar más. Reintentar'),
              )
            : CircularProgressIndicator(color: acento),
      ),
    );
  }
}

/// Mensaje a pantalla completa del catálogo (sin resultados o con error).
class CatalogoMensaje extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String? detalle;
  final String accion;
  final VoidCallback onAccion;

  const CatalogoMensaje({
    super.key,
    required this.icono,
    required this.titulo,
    this.detalle,
    required this.accion,
    required this.onAccion,
  });

  @override
  Widget build(BuildContext context) {
    final gris = HomeEstilo.textoSuave(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 56, color: gris),
            const SizedBox(height: 12),
            Text(
              titulo,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            if (detalle != null) ...[
              const SizedBox(height: 4),
              Text(
                detalle!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: gris),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onAccion,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryLight,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(accion),
            ),
          ],
        ),
      ),
    );
  }
}

/// Barra inferior con lo que hay en el carrito. Vacío, no ocupa lugar.
class CatalogoBarraCarrito extends StatelessWidget {
  const CatalogoBarraCarrito({super.key});

  @override
  Widget build(BuildContext context) {
    final items = context.watch<CarritoProvider>().items;
    if (items.isEmpty) return const SizedBox.shrink();

    final total = items.fold<double>(
      0,
      (suma, item) =>
          suma +
          item.cantidad *
              HomeProductoCard.precioVigente(context, item.producto),
    );
    final cantidad = items.length == 1
        ? '1 producto'
        : '${items.length} productos';

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Material(
          color: AppColors.secondaryLight,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => NavegacionCarrito.abrir(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: AppColors.primaryDark),
                child: Row(
                  children: [
                    const Icon(
                      Icons.shopping_cart_outlined,
                      color: AppColors.primaryDark,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        // Sin esto la barra ocupa toda la pantalla
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(cantidad, style: const TextStyle(fontSize: 12)),
                          Text(
                            'Bs ${total.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Text(
                      'Ver carrito',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right,
                      color: AppColors.primaryDark,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
