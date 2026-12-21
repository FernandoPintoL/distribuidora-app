import 'package:flutter/material.dart';
import '../../models/models.dart';
import '../../screens/cliente/widgets/home/home_estilo.dart';
import '../../screens/pedidos/widgets/direccion_widget.dart';

/// Hoja con las direcciones del cliente. Tocar una la devuelve y cierra.
class DireccionSelectorModal extends StatelessWidget {
  final List<ClientAddress> direcciones;
  final ClientAddress? elegida;

  const DireccionSelectorModal({
    super.key,
    required this.direcciones,
    required this.elegida,
  });

  static Future<ClientAddress?> mostrar(
    BuildContext context, {
    required List<ClientAddress> direcciones,
    required ClientAddress? elegida,
  }) => showModalBottomSheet<ClientAddress>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).cardColor,
    builder: (_) =>
        DireccionSelectorModal(direcciones: direcciones, elegida: elegida),
  );

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              '¿Dónde entregamos el pedido?',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: direcciones.length,
              separatorBuilder: (_, _) =>
                  Divider(height: 1, color: HomeEstilo.borde(context)),
              itemBuilder: (_, i) {
                final direccion = direcciones[i];
                final actual = direccion.id == elegida?.id;
                return InkWell(
                  onTap: () => Navigator.pop(context, direccion),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(
                          actual
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                          color: actual
                              ? HomeEstilo.acento(context)
                              : HomeEstilo.textoSuave(context),
                          semanticLabel: actual ? 'Elegida' : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: DireccionTexto(direccion)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
