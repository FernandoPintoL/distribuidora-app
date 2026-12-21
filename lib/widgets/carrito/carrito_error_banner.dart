import 'package:flutter/material.dart';
import '../../extensions/carrito_theme_extension.dart';
import '../../screens/cliente/widgets/home/home_estilo.dart';

/// Aviso de error del carrito, que se puede cerrar.
class CarritoErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback onClose;

  const CarritoErrorBanner({
    super.key,
    required this.message,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(left: 12),
      decoration: BoxDecoration(
        color: context.carritoWarningBg,
        borderRadius: BorderRadius.circular(HomeEstilo.radio),
        border: Border.all(color: context.carritoWarningBorder),
      ),
      child: Row(
        children: [
          Icon(
            Icons.warning_rounded,
            color: context.carritoWarningIcon,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                message,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: context.carritoWarningText,
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: onClose,
            tooltip: 'Cerrar aviso',
            icon: const Icon(Icons.close, size: 18),
            color: context.carritoWarningIcon,
          ),
        ],
      ),
    );
  }
}
