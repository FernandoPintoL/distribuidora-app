import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../config/app_colors.dart';
import '../../../providers/providers.dart';
import '../../cliente/widgets/home/home_estilo.dart';

/// Buscador del catálogo, sobre el azul de la barra superior.
class CatalogoBuscador extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onBuscar;
  final VoidCallback onLimpiar;
  final String hint;

  /// Botón a la derecha del campo.
  final Widget? accion;

  const CatalogoBuscador({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onBuscar,
    required this.onLimpiar,
    this.hint = 'Buscar productos...',
    this.accion,
  });

  @override
  Widget build(BuildContext context) {
    final gris = HomeEstilo.textoSuave(context);
    final borde = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide.none,
    );
    final azul = Theme.of(context).primaryColor;
    return Container(
      decoration: BoxDecoration(
        color: azul,
        // Tapa la línea que deja el redondeo de píxeles bajo la barra
        boxShadow: [BoxShadow(color: azul, offset: const Offset(0, -1))],
      ),
      padding: EdgeInsets.fromLTRB(16, 2, accion == null ? 16 : 4, 12),
      child: Row(
        children: [
          Expanded(
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, valor, _) => TextField(
                controller: controller,
                focusNode: focusNode,
                onSubmitted: (_) => onBuscar(),
                textInputAction: TextInputAction.search,
                style: const TextStyle(fontSize: 15),
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: TextStyle(color: gris, fontSize: 15),
                  filled: true,
                  fillColor: Theme.of(context).cardColor,
                  border: borde,
                  enabledBorder: borde,
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: AppColors.secondaryLight,
                      width: 2,
                    ),
                  ),
                  prefixIcon: Icon(Icons.search, color: gris, size: 22),
                  suffixIcon: valor.text.isEmpty
                      ? null
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              onPressed: onLimpiar,
                              tooltip: 'Borrar búsqueda',
                              icon: Icon(Icons.close, size: 20, color: gris),
                            ),
                            IconButton(
                              onPressed: onBuscar,
                              tooltip: 'Buscar',
                              icon: Icon(
                                Icons.arrow_forward,
                                size: 22,
                                color: HomeEstilo.acento(context),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
          ?accion,
        ],
      ),
    );
  }
}

/// Filtros por categoría y por marca. Se pueden combinar: cada pestaña muestra
/// lo que tiene elegido aunque no sea la visible.
class CatalogoFiltros extends StatefulWidget {
  /// Se llama después de cambiar un filtro.
  final VoidCallback onCambio;

  const CatalogoFiltros({super.key, required this.onCambio});

  @override
  State<CatalogoFiltros> createState() => _CatalogoFiltrosState();
}

class _CatalogoFiltrosState extends State<CatalogoFiltros> {
  bool _verMarcas = false;

  static int? _id(Map<String, dynamic> opcion) =>
      int.tryParse('${opcion['id']}');

  static String? _elegido(List<Map<String, dynamic>> opciones, int? id) {
    if (id == null) return null;
    for (final opcion in opciones) {
      if (_id(opcion) == id) return '${opcion['nombre'] ?? ''}';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final filtros = context.watch<FiltrosProductoProvider>();
    final categorias = filtros.categorias;
    final marcas = filtros.marcas;
    if (categorias.isEmpty && marcas.isEmpty) return const SizedBox.shrink();

    // Con un solo tipo de filtro no hay nada que alternar
    final ambos = categorias.isNotEmpty && marcas.isNotEmpty;
    final verMarcas = ambos ? _verMarcas : categorias.isEmpty;
    final opciones = verMarcas ? marcas : categorias;
    final elegida = verMarcas
        ? filtros.marcaIdSeleccionada
        : filtros.categoriaIdSeleccionada;

    void elegir(int? id) {
      verMarcas
          ? filtros.seleccionarMarca(id)
          : filtros.seleccionarCategoria(id);
      widget.onCambio();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (ambos)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: HomeEstilo.margen),
            child: Row(
              children: [
                _Pestana(
                  titulo: 'Categorías',
                  elegido: _elegido(
                    categorias,
                    filtros.categoriaIdSeleccionada,
                  ),
                  activa: !verMarcas,
                  onTap: () => setState(() => _verMarcas = false),
                ),
                _Pestana(
                  titulo: 'Marcas',
                  elegido: _elegido(marcas, filtros.marcaIdSeleccionada),
                  activa: verMarcas,
                  onTap: () => setState(() => _verMarcas = true),
                ),
              ],
            ),
          ),
        SingleChildScrollView(
          // Cada lista arranca desde el principio al cambiar de pestaña
          key: ValueKey(verMarcas),
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
          child: Row(
            children: [
              _Chip(
                texto: 'Todas',
                elegido: elegida == null,
                onTap: () => elegir(null),
              ),
              for (final opcion in opciones)
                _Chip(
                  texto: '${opcion['nombre'] ?? ''}',
                  elegido: elegida != null && _id(opcion) == elegida,
                  onTap: () => elegir(_id(opcion)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Pestana extends StatelessWidget {
  final String titulo;
  final String? elegido;
  final bool activa;
  final VoidCallback onTap;

  const _Pestana({
    required this.titulo,
    required this.elegido,
    required this.activa,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final acento = HomeEstilo.acento(context);
    return Expanded(
      child: Semantics(
        selected: activa,
        button: true,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: activa ? acento : HomeEstilo.borde(context),
                  width: 2,
                ),
              ),
            ),
            child: Text(
              elegido == null ? titulo : '$titulo: $elegido',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: activa ? FontWeight.w700 : FontWeight.w500,
                color: activa ? acento : HomeEstilo.textoSuave(context),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String texto;
  final bool elegido;
  final VoidCallback onTap;

  const _Chip({
    required this.texto,
    required this.elegido,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    final fondo = elegido
        ? HomeEstilo.acento(context)
        : Theme.of(context).cardColor;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        selected: elegido,
        button: true,
        child: Material(
          color: fondo,
          shape: StadiumBorder(
            side: BorderSide(
              color: elegido ? fondo : HomeEstilo.borde(context),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 40),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              alignment: Alignment.center,
              child: Text(
                texto,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: !elegido
                      ? null
                      : (oscuro ? AppColors.primaryDark : Colors.white),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
