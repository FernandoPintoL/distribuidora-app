import 'package:flutter/material.dart';
import 'home_estilo.dart';

class HomeAcceso {
  final IconData icono;
  final String titulo;
  final VoidCallback onTap;

  const HomeAcceso(this.icono, this.titulo, this.onTap);
}

/// Fila de accesos rápidos.
class HomeAccesosRapidos extends StatelessWidget {
  final List<HomeAcceso> accesos;

  const HomeAccesosRapidos({super.key, required this.accesos});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: HomeEstilo.margen),
      child: Row(
        children: [
          for (final (i, acceso) in accesos.indexed) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(
              child: Material(
                color: Theme.of(context).cardColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(HomeEstilo.radio),
                  side: BorderSide(color: HomeEstilo.borde(context)),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: acceso.onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 12,
                    ),
                    child: Column(
                      children: [
                        Icon(
                          acceso.icono,
                          size: 26,
                          color: HomeEstilo.acento(context),
                        ),
                        const SizedBox(height: 6),
                        // Alto fijo: todas las tarjetas miden lo mismo aunque
                        // un título se achique para entrar
                        SizedBox(
                          height: MediaQuery.textScalerOf(context).scale(16),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              acceso.titulo,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Categorías con productos disponibles, en carrusel horizontal.
class HomeCategorias extends StatelessWidget {
  /// Mapas `{id, nombre}` de FiltrosProductoProvider.
  final List<Map<String, dynamic>> categorias;
  final ValueChanged<int> onSeleccionar;

  const HomeCategorias({
    super.key,
    required this.categorias,
    required this.onSeleccionar,
  });

  /// El servidor no manda imagen de categoría: ícono y color según el nombre.
  static (IconData, Color) _aspecto(String nombre) {
    final n = nombre.toLowerCase();
    bool tiene(List<String> claves) => claves.any(n.contains);

    if (tiene(['cervez', 'malta'])) {
      return (Icons.sports_bar, const Color(0xFFD97706));
    }
    if (tiene(['agua'])) return (Icons.water_drop, const Color(0xFF0284C7));
    if (tiene(['jugo', 'néctar', 'nectar', 'zumo'])) {
      return (Icons.local_drink, const Color(0xFFEA580C));
    }
    if (tiene(['energ', 'isot', 'hidrat'])) {
      return (Icons.bolt, const Color(0xFF7C3AED));
    }
    if (tiene(['vino', 'licor', 'singani', 'whisky', 'alcoh'])) {
      return (Icons.wine_bar, const Color(0xFF9F1239));
    }
    if (tiene(['gaseosa', 'soda', 'refresco', 'bebida'])) {
      return (Icons.local_drink, const Color(0xFFDC2626));
    }
    if (tiene(['combo', 'promo', 'oferta'])) {
      return (Icons.card_giftcard, const Color(0xFFB8860B));
    }
    if (tiene(['galleta', 'snack', 'dulce', 'golosina'])) {
      return (Icons.cookie, const Color(0xFFA16207));
    }
    if (tiene(['limpieza', 'deterg', 'higiene'])) {
      return (Icons.cleaning_services, const Color(0xFF059669));
    }
    return (Icons.category, const Color(0xFF475569));
  }

  @override
  Widget build(BuildContext context) {
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final categoria in categorias)
            if (int.tryParse('${categoria['id']}') case final int id)
              _buildCategoria(id, '${categoria['nombre'] ?? ''}', oscuro),
        ],
      ),
    );
  }

  Widget _buildCategoria(int id, String nombre, bool oscuro) {
    final (icono, base) = _aspecto(nombre);
    final color = oscuro ? Color.lerp(base, Colors.white, 0.35)! : base;
    return InkWell(
      onTap: () => onSeleccionar(id),
      borderRadius: BorderRadius.circular(HomeEstilo.radio),
      child: Container(
        width: 84,
        padding: const EdgeInsets.all(4),
        child: Column(
          children: [
            Container(
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withValues(alpha: oscuro ? 0.20 : 0.12),
                borderRadius: BorderRadius.circular(HomeEstilo.radio),
              ),
              child: Icon(icono, size: 30, color: color),
            ),
            const SizedBox(height: 6),
            Text(
              nombre,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
