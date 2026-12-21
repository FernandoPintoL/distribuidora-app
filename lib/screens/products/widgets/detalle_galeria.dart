import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';
import '../../../config/app_urls.dart';
import '../../../models/models.dart';
import '../../cliente/widgets/home/home_estilo.dart';

/// Fotos del producto, en una tarjeta que entra sobre el azul de la barra.
class DetalleGaleria extends StatefulWidget {
  final Producto producto;

  /// "Oferta" o "Combo"; null = sin etiqueta.
  final String? etiqueta;

  const DetalleGaleria({super.key, required this.producto, this.etiqueta});

  @override
  State<DetalleGaleria> createState() => _DetalleGaleriaState();
}

class _DetalleGaleriaState extends State<DetalleGaleria> {
  static const double _alto = 280;

  late final List<String> _urls;
  int _actual = 0;

  @override
  void initState() {
    super.initState();
    // La foto principal va primero, igual que en la tarjeta del catálogo
    final principal = widget.producto.imagenPrincipal;
    _urls = [
      for (final imagen in [
        ?principal,
        ...?widget.producto.imagenes?.where((i) => i != principal),
      ])
        if (imagen.url.isNotEmpty)
          imagen.url.startsWith('http')
              ? imagen.url
              : '${AppUrls.baseUrlWeb}${imagen.url}',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final sinImagen = Container(
      color: HomeEstilo.fondoSuave(context),
      alignment: Alignment.center,
      child: Icon(
        Icons.inventory_2_outlined,
        size: 72,
        color: HomeEstilo.textoSuave(context),
      ),
    );
    final azul = Theme.of(context).primaryColor;

    return Stack(
      children: [
        Container(
          height: _alto / 2,
          decoration: BoxDecoration(
            color: azul,
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(24),
            ),
            boxShadow: [BoxShadow(color: azul, offset: const Offset(0, -1))],
          ),
        ),
        Container(
          height: _alto,
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          clipBehavior: Clip.antiAlias,
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: HomeEstilo.borde(context)),
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: _urls.isEmpty
                    ? sinImagen
                    : PageView.builder(
                        itemCount: _urls.length,
                        onPageChanged: (i) => setState(() => _actual = i),
                        itemBuilder: (_, i) => CachedNetworkImage(
                          imageUrl: _urls[i],
                          fit: BoxFit.contain,
                          memCacheHeight: 840,
                          errorWidget: (_, _, _) => sinImagen,
                        ),
                      ),
              ),
              if (widget.etiqueta case final String etiqueta)
                Positioned(top: 12, right: 12, child: _Etiqueta(etiqueta)),
              if (_urls.length > 1)
                Positioned(
                  bottom: 12,
                  left: 0,
                  right: 0,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _urls.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _actual ? 20 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: i == _actual
                                ? AppColors.secondary
                                : Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Etiqueta extends StatelessWidget {
  final String texto;

  const _Etiqueta(this.texto);

  @override
  Widget build(BuildContext context) {
    final oferta = texto == 'Oferta';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: oferta ? AppColors.secondaryLight : AppColors.primaryLight,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: oferta ? AppColors.primaryDark : Colors.white,
        ),
      ),
    );
  }
}
