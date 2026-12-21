import 'package:flutter/material.dart';
import 'resumen_piezas.dart';

/// Envío a domicilio (DELIVERY) o retiro en almacén (PICKUP).
class TipoEntregaWidget extends StatelessWidget {
  final String tipoEntregaSeleccionado;
  final ValueChanged<String> onTipoEntregaChanged;

  const TipoEntregaWidget({
    super.key,
    required this.tipoEntregaSeleccionado,
    required this.onTipoEntregaChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: ResumenOpcion(
            icono: Icons.local_shipping_outlined,
            titulo: 'Envío',
            elegido: tipoEntregaSeleccionado == 'DELIVERY',
            onTap: () => onTipoEntregaChanged('DELIVERY'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ResumenOpcion(
            icono: Icons.storefront_outlined,
            titulo: 'Retiro',
            elegido: tipoEntregaSeleccionado == 'PICKUP',
            onTap: () => onTipoEntregaChanged('PICKUP'),
          ),
        ),
      ],
    );
  }
}
