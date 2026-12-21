import 'package:flutter/material.dart';
import '../../../../config/app_colors.dart';

/// Colores y medidas compartidas por las secciones del inicio del cliente.
class HomeEstilo {
  HomeEstilo._();

  static const double margen = 16;
  static const double radio = 14;

  static bool _oscuro(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  /// Azul de marca sobre fondo claro; dorado claro en modo oscuro, donde el
  /// azul marino no se distingue del fondo.
  static Color acento(BuildContext context) =>
      _oscuro(context) ? AppColors.secondaryLight : AppColors.primary;

  static Color textoSuave(BuildContext context) =>
      _oscuro(context) ? Colors.white60 : const Color(0xFF64748B);

  static Color borde(BuildContext context) =>
      _oscuro(context) ? const Color(0xFF333333) : const Color(0xFFE2E8F0);

  /// Fondo de los íconos y de las imágenes de producto.
  static Color fondoSuave(BuildContext context) =>
      _oscuro(context) ? const Color(0xFF2A2A2A) : const Color(0xFFF1F5F9);

  static BoxDecoration tarjeta(BuildContext context) => BoxDecoration(
    color: Theme.of(context).cardColor,
    borderRadius: BorderRadius.circular(radio),
    border: Border.all(color: borde(context)),
  );
}

/// Título de sección con enlace opcional a la derecha ("Ver todos").
class HomeTituloSeccion extends StatelessWidget {
  final String titulo;
  final String accion;
  final VoidCallback onAccion;

  const HomeTituloSeccion({
    super.key,
    required this.titulo,
    required this.accion,
    required this.onAccion,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: HomeEstilo.margen, right: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              titulo,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
          TextButton(
            onPressed: onAccion,
            style: TextButton.styleFrom(
              foregroundColor: HomeEstilo.acento(context),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  accion,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Icon(Icons.chevron_right, size: 18),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Aviso dentro de una sección (vacía o con error), con una acción.
class HomeAviso extends StatelessWidget {
  final IconData icono;
  final String mensaje;
  final String accion;
  final VoidCallback onAccion;

  const HomeAviso({
    super.key,
    required this.icono,
    required this.mensaje,
    required this.accion,
    required this.onAccion,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: HomeEstilo.margen),
      padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
      decoration: HomeEstilo.tarjeta(context),
      child: Row(
        children: [
          Icon(icono, color: HomeEstilo.textoSuave(context)),
          const SizedBox(width: 12),
          Expanded(child: Text(mensaje, style: const TextStyle(fontSize: 14))),
          TextButton(
            onPressed: onAccion,
            style: TextButton.styleFrom(
              foregroundColor: HomeEstilo.acento(context),
            ),
            child: Text(accion),
          ),
        ],
      ),
    );
  }
}
