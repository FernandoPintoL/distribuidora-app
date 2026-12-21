import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';
import '../../cliente/widgets/home/home_estilo.dart';

/// Título de una sección del resumen.
class ResumenTitulo extends StatelessWidget {
  final String titulo;

  /// Separación con lo anterior.
  final double arriba;

  const ResumenTitulo(this.titulo, {super.key, this.arriba = 24});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: arriba, bottom: 10),
      child: Text(
        titulo,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Botón para elegir una entre varias opciones (entrega, día, hora).
class ResumenOpcion extends StatelessWidget {
  final IconData? icono;
  final String titulo;
  final String? detalle;
  final bool elegido;

  /// Del ícono y, si está elegida, del fondo; null = azul de marca.
  final Color? color;

  /// null = no se puede elegir.
  final VoidCallback? onTap;

  const ResumenOpcion({
    super.key,
    this.icono,
    required this.titulo,
    this.detalle,
    required this.elegido,
    this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final propio = this.color ?? AppColors.primaryLight;
    final fondo = elegido ? propio : Theme.of(context).cardColor;
    final color = elegido
        ? Colors.white
        : Theme.of(context).colorScheme.onSurface;

    return Semantics(
      button: true,
      selected: elegido,
      child: Opacity(
        opacity: onTap == null && !elegido ? 0.4 : 1,
        child: Material(
          color: fondo,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: elegido ? propio : HomeEstilo.borde(context),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (icono != null) ...[
                          Icon(
                            icono,
                            size: 20,
                            color: elegido ? color : this.color ?? color,
                          ),
                          const SizedBox(width: 8),
                        ],
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              titulo,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: color,
                              ),
                            ),
                            if (detalle != null)
                              Text(
                                detalle!,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: elegido
                                      ? Colors.white
                                      : HomeEstilo.textoSuave(context),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
