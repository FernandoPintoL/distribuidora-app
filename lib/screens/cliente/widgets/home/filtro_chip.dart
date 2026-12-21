import 'package:flutter/material.dart';
import '../../../../config/app_colors.dart';
import 'home_estilo.dart';

/// Filtro en forma de píldora, con su color y cuántos hay (opcionales).
class FiltroChip extends StatelessWidget {
  final String nombre;
  final bool activo;
  final VoidCallback onTap;
  final Color? color;
  final String? cantidad;

  /// A la derecha: abre una lista para elegir.
  final IconData? icono;

  const FiltroChip({
    super.key,
    required this.nombre,
    required this.activo,
    required this.onTap,
    this.color,
    this.cantidad,
    this.icono,
  });

  @override
  Widget build(BuildContext context) {
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    final fondo = activo
        ? HomeEstilo.acento(context)
        : Theme.of(context).cardColor;
    final texto = !activo
        ? null
        : (oscuro ? AppColors.primaryDark : Colors.white);
    // En un Wrap el ancho es limitado y un nombre largo se corta; en una fila
    // que se desplaza es infinito y no hace falta
    return LayoutBuilder(
      builder: (context, limites) => _build(context, limites, fondo, texto),
    );
  }

  Widget _build(
    BuildContext context,
    BoxConstraints limites,
    Color fondo,
    Color? texto,
  ) {
    final punto = color;
    final total = cantidad;
    final etiqueta = Text(
      nombre,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: texto),
    );

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        selected: activo,
        button: true,
        child: Material(
          color: fondo,
          shape: StadiumBorder(
            side: BorderSide(color: activo ? fondo : HomeEstilo.borde(context)),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 40),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                // Dentro de un Wrap ocuparía todo el ancho
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (punto != null) ...[
                    CircleAvatar(radius: 4, backgroundColor: punto),
                    const SizedBox(width: 8),
                  ],
                  if (limites.hasBoundedWidth)
                    Flexible(child: etiqueta)
                  else
                    etiqueta,
                  if (total != null) ...[
                    const SizedBox(width: 6),
                    Text(
                      total,
                      style: TextStyle(
                        fontSize: 13,
                        color: texto ?? HomeEstilo.textoSuave(context),
                      ),
                    ),
                  ],
                  if (icono != null) ...[
                    const SizedBox(width: 4),
                    Icon(icono, size: 18, color: texto),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
