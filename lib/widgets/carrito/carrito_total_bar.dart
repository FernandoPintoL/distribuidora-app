import 'package:flutter/material.dart';
import '../../extensions/theme_extension.dart';

/// Barra inferior del carrito con el total a pagar y la acción principal.
///
/// Con [onSecondary] (p. ej. al editar una proforma) muestra dos botones en
/// una fila bajo el total: la acción secundaria y la principal.
class CarritoTotalBar extends StatelessWidget {
  final double total;
  final VoidCallback? onCheckout;
  final bool isLoading;
  final String checkoutLabel;
  final IconData? checkoutIcon;
  final VoidCallback? onSecondary;
  final String? secondaryLabel;
  final IconData? secondaryIcon;

  const CarritoTotalBar({
    super.key,
    required this.total,
    this.onCheckout,
    this.isLoading = false,
    this.checkoutLabel = 'Continuar',
    this.checkoutIcon,
    this.onSecondary,
    this.secondaryLabel,
    this.secondaryIcon,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final isDark = context.isDark;
    final dosBotones = onSecondary != null && secondaryLabel != null;

    final totalWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Total a pagar', style: TextStyle(color: colorScheme.onSurfaceVariant)),
        const SizedBox(height: 4),
        Text(
          'Bs ${total.toStringAsFixed(2)}',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: colorScheme.secondary,
            fontSize: 20,
          ),
        ),
      ],
    );

    final botonPrincipal = onCheckout == null
        ? null
        : ElevatedButton(
            onPressed: isLoading ? null : onCheckout,
            style: ElevatedButton.styleFrom(
              backgroundColor: colorScheme.secondary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: isLoading
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(colorScheme.onSecondary),
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (checkoutIcon != null) ...[
                        Icon(checkoutIcon, size: 18),
                        const SizedBox(width: 6),
                      ],
                      Flexible(
                        child: Text(
                          checkoutLabel,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
          );

    return Container(
      decoration: BoxDecoration(
        color: isDark ? colorScheme.surface : Colors.white,
        border: Border(top: BorderSide(color: colorScheme.outline.withAlpha(50), width: 1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(isDark ? 50 : 30),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 12,
        bottom: 12 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        top: false,
        child: dosBotones
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  totalWidget,
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: isLoading ? null : onSecondary,
                          icon: Icon(secondaryIcon ?? Icons.local_shipping_outlined, size: 18),
                          label: Text(secondaryLabel!, overflow: TextOverflow.ellipsis),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      ),
                      if (botonPrincipal != null) ...[
                        const SizedBox(width: 10),
                        Expanded(child: botonPrincipal),
                      ],
                    ],
                  ),
                ],
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  totalWidget,
                  if (botonPrincipal != null) botonPrincipal,
                ],
              ),
      ),
    );
  }
}
