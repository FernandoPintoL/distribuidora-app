import 'package:flutter/material.dart';
import '../../providers/providers.dart';
import '../../screens/cliente/widgets/home/home_estilo.dart';

/// Recuerda que el carrito está modificando una proforma que ya existe.
class CarritoEditandoProformaBanner extends StatelessWidget {
  final CarritoProvider carritoProvider;

  const CarritoEditandoProformaBanner({
    super.key,
    required this.carritoProvider,
  });

  @override
  Widget build(BuildContext context) {
    final proforma = carritoProvider.proformaEditando;
    if (proforma == null) return const SizedBox.shrink();

    final acento = HomeEstilo.acento(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: acento.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(HomeEstilo.radio),
      ),
      child: Row(
        children: [
          Icon(Icons.edit_note, color: acento),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Editando la proforma ${proforma.numero}',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: acento,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
