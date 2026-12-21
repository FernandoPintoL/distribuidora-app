import 'package:flutter/material.dart';
import '../../../models/models.dart';
import '../../cliente/widgets/home/home_estilo.dart';

/// Qué productos no alcanzan, según la respuesta del servidor.
class StockInsuficienteDialog extends StatelessWidget {
  final String mensaje;
  final List<Map<String, dynamic>> productos;

  const StockInsuficienteDialog({
    super.key,
    required this.mensaje,
    required this.productos,
  });

  static Future<void> mostrar(BuildContext context, ApiResponse respuesta) {
    final productos = respuesta.additionalData?['productos_sin_stock'];
    return showDialog<void>(
      context: context,
      builder: (_) => StockInsuficienteDialog(
        mensaje: respuesta.message,
        productos: [
          if (productos is List)
            for (final p in productos)
              if (p is Map) Map<String, dynamic>.from(p),
        ],
      ),
    );
  }

  static String _entero(dynamic valor) =>
      (num.tryParse('$valor') ?? 0).toStringAsFixed(0);

  @override
  Widget build(BuildContext context) {
    final suave = TextStyle(
      fontSize: 13,
      color: HomeEstilo.textoSuave(context),
    );
    return AlertDialog(
      title: const Text('Stock insuficiente'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (productos.isEmpty)
              Text(mensaje)
            else
              for (final p in productos)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${p['producto'] ?? 'Producto'}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Pediste ${_entero(p['requerido'])} · '
                        'Disponible ${_entero(p['disponible'])}',
                        style: suave,
                      ),
                      Text(
                        'Faltan ${_entero(p['faltante'])}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                  ),
                ),
            const SizedBox(height: 4),
            Text(
              'Es posible que otro pedido haya tomado estos productos antes. '
              'Vuelve al carrito y ajusta las cantidades.',
              style: suave,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: TextButton.styleFrom(
            foregroundColor: HomeEstilo.acento(context),
          ),
          child: const Text('Entendido'),
        ),
      ],
    );
  }
}
