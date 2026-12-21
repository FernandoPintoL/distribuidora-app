import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';
import '../../../models/models.dart';
import '../../cliente/widgets/home/home_estilo.dart';

String _nombre(ComboItem item) =>
    item.productoNombre ?? item.producto?.nombre ?? 'Producto';

String _numero(num n) => n == n.roundToDouble() ? '${n.toInt()}' : '$n';

/// Componentes fijos del combo, con la cantidad total para [cantidad] combos.
class DetalleComboIncluido extends StatelessWidget {
  final List<ComboItem> items;
  final int cantidad;
  final bool esPreventista;

  const DetalleComboIncluido({
    super.key,
    required this.items,
    required this.cantidad,
    required this.esPreventista,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        children: [
          for (final (i, item) in items.indexed) ...[
            if (i > 0) Divider(height: 1, color: HomeEstilo.borde(context)),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Container(
                    constraints: const BoxConstraints(minWidth: 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: HomeEstilo.fondoSuave(context),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${_numero(item.cantidad * cantidad)} ×',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: HomeEstilo.acento(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _DatosComponente(
                      item: item,
                      esPreventista: esPreventista,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Componentes opcionales: se marcan y se elige cuántos.
class DetalleComboOpcionales extends StatelessWidget {
  final List<ComboItem> items;

  /// Cantidad elegida por id de componente; sin entrada, no está elegido.
  final Map<int, int> elegidos;
  final bool esPreventista;

  /// Cantidad nueva del componente, o null para quitarlo.
  final void Function(ComboItem item, int? cantidad) onCambio;

  const DetalleComboOpcionales({
    super.key,
    required this.items,
    required this.elegidos,
    required this.esPreventista,
    required this.onCambio,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final (i, item) in items.indexed)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
            child: _buildOpcion(context, item, elegidos[item.id]),
          ),
      ],
    );
  }

  Widget _buildOpcion(BuildContext context, ComboItem item, int? cantidad) {
    final elegido = cantidad != null;
    final acento = HomeEstilo.acento(context);
    void alternar() => onCambio(
      item,
      elegido ? null : (item.cantidad < 1 ? 1 : item.cantidad.toInt()),
    );

    return Material(
      color: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(HomeEstilo.radio),
        side: elegido
            ? const BorderSide(color: AppColors.secondary, width: 1.5)
            : BorderSide(color: HomeEstilo.borde(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alternar,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
          child: Row(
            children: [
              Checkbox(
                value: elegido,
                onChanged: (_) => alternar(),
                activeColor: acento,
                checkColor: Theme.of(context).cardColor,
              ),
              Expanded(
                child: _DatosComponente(
                  item: item,
                  esPreventista: esPreventista,
                ),
              ),
              if (elegido) ...[
                IconButton(
                  onPressed: cantidad > 1
                      ? () => onCambio(item, cantidad - 1)
                      : null,
                  tooltip: 'Quitar uno',
                  color: acento,
                  icon: const Icon(Icons.remove, size: 20),
                ),
                Text(
                  '$cantidad',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                IconButton(
                  onPressed: () => onCambio(item, cantidad + 1),
                  tooltip: 'Agregar uno',
                  color: acento,
                  icon: const Icon(Icons.add, size: 20),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DatosComponente extends StatelessWidget {
  final ComboItem item;
  final bool esPreventista;

  const _DatosComponente({required this.item, required this.esPreventista});

  @override
  Widget build(BuildContext context) {
    final stock = item.stockDisponible;
    final precio = item.precioUnitario;
    final sku = item.productoSku ?? item.producto?.sku;

    // Datos para armar el pedido: solo le sirven al preventista
    final interno = [
      if (sku != null && sku.isNotEmpty) 'SKU: $sku',
      if (stock != null) 'Stock: ${_numero(stock)}',
      if (item.esCuelloBotella ?? false) 'Límite del combo',
      if (item.combosPosibles != null)
        'Alcanza para ${item.combosPosibles} combos',
    ];
    final suave = TextStyle(
      fontSize: 12,
      color: HomeEstilo.textoSuave(context),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _nombre(item),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            height: 1.25,
          ),
        ),
        if (precio != null && precio > 0)
          Text('Bs ${precio.toStringAsFixed(2)} c/u', style: suave),
        if (esPreventista && interno.isNotEmpty)
          Text(interno.join(' · '), style: suave)
        else if (stock != null && stock <= 0)
          Text(
            'Sin stock',
            style: suave.copyWith(color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
  }
}
