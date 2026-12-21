import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../models/models.dart';
import '../../cliente/widgets/home/home_estilo.dart';
import '../../cliente/widgets/home/home_productos.dart';

/// Foto cuadrada de un producto, para listas.
class ProductoMiniatura extends StatelessWidget {
  final Producto? producto;
  final double lado;

  const ProductoMiniatura({
    super.key,
    required this.producto,
    required this.lado,
  });

  @override
  Widget build(BuildContext context) {
    final p = producto;
    final url = p == null ? null : HomeProductoCard.urlImagen(p);
    final sinImagen = Container(
      color: HomeEstilo.fondoSuave(context),
      alignment: Alignment.center,
      child: Icon(
        Icons.inventory_2_outlined,
        size: 28,
        color: HomeEstilo.textoSuave(context),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: lado,
        height: lado,
        child: url == null
            ? sinImagen
            : ColoredBox(
                color: Colors.white,
                child: CachedNetworkImage(
                  imageUrl: url,
                  fit: BoxFit.contain,
                  memCacheHeight: 216,
                  errorWidget: (_, _, _) => sinImagen,
                ),
              ),
      ),
    );
  }
}
