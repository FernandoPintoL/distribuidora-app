import 'package:flutter/material.dart';
import '../../products/widgets/rangos_precio.dart';
import 'home/home_estilo.dart';

/// Un monto con su nombre encima.
class CreditoMonto extends StatelessWidget {
  final String nombre;
  final String valor;

  const CreditoMonto(this.nombre, this.valor, {super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        nombre,
        style: TextStyle(fontSize: 13, color: HomeEstilo.textoSuave(context)),
      ),
      const SizedBox(height: 2),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          valor,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
    ],
  );
}

/// Un pago de una deuda; los anulados salen tachados.
class CreditoPago extends StatelessWidget {
  final String fecha;
  final String detalle;
  final String monto;
  final bool anulado;

  const CreditoPago({
    super.key,
    required this.fecha,
    required this.detalle,
    required this.monto,
    required this.anulado,
  });

  @override
  Widget build(BuildContext context) {
    final suave = HomeEstilo.textoSuave(context);

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fecha,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (detalle.isNotEmpty)
                  Text(detalle, style: TextStyle(fontSize: 13, color: suave)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            monto,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: anulado ? suave : RangoEnCarrito.verde(context),
              decoration: anulado ? TextDecoration.lineThrough : null,
            ),
          ),
        ],
      ),
    );
  }
}
