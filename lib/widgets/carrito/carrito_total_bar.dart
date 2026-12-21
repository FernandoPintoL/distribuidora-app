import 'package:flutter/material.dart';
import '../../config/app_colors.dart';
import '../../screens/cliente/widgets/home/home_estilo.dart';

/// Barra inferior del carrito con el total a pagar y la acción principal.
///
/// Con [onSecondary] (p. ej. al editar una proforma) suma un segundo botón.
class CarritoTotalBar extends StatelessWidget {
  final double total;

  /// Lo que se ahorra respecto del precio normal; 0 = no se muestra.
  final double ahorro;
  final VoidCallback onCheckout;
  final bool isLoading;
  final String checkoutLabel;
  final VoidCallback? onSecondary;
  final String secondaryLabel;

  const CarritoTotalBar({
    super.key,
    required this.total,
    required this.onCheckout,
    this.ahorro = 0,
    this.isLoading = false,
    this.checkoutLabel = 'Continuar',
    this.onSecondary,
    this.secondaryLabel = '',
  });

  static const _forma = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(10)),
  );

  @override
  Widget build(BuildContext context) {
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    final acento = HomeEstilo.acento(context);

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border(top: BorderSide(color: HomeEstilo.borde(context))),
      ),
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        12 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Total a pagar',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (ahorro >= 0.01)
                        Text(
                          'Ahorras Bs ${ahorro.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: oscuro
                                ? AppColors.success
                                : const Color(0xFF15803D),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Bs ${total.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: acento,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                if (onSecondary != null) ...[
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        onPressed: isLoading ? null : onSecondary,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          foregroundColor: acento,
                          side: BorderSide(color: acento),
                          shape: _forma,
                        ),
                        child: _buildTexto(secondaryLabel),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: FilledButton(
                      onPressed: isLoading ? null : onCheckout,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        backgroundColor: AppColors.secondaryLight,
                        foregroundColor: AppColors.primaryDark,
                        shape: _forma,
                      ),
                      child: isLoading
                          ? SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: acento,
                              ),
                            )
                          : _buildTexto(checkoutLabel),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTexto(String texto) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      texto,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
    ),
  );
}
