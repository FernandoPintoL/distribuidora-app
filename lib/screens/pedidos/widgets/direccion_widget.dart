import 'package:flutter/material.dart';
import '../../../models/models.dart';
import '../../cliente/widgets/home/home_estilo.dart';

/// Dirección donde se entrega el pedido, con la opción de cambiarla o agregar.
class DireccionWidget extends StatelessWidget {
  final ClientAddress? direccion;
  final int cantidadDirecciones;
  final VoidCallback onCambiar;
  final VoidCallback onAgregar;

  const DireccionWidget({
    super.key,
    required this.direccion,
    required this.cantidadDirecciones,
    required this.onCambiar,
    required this.onAgregar,
  });

  @override
  Widget build(BuildContext context) {
    final elegida = direccion;
    final acento = HomeEstilo.acento(context);
    final estilo = TextButton.styleFrom(foregroundColor: acento);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.location_on_outlined,
                color: elegida == null
                    ? Theme.of(context).colorScheme.error
                    : acento,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: elegida != null
                    ? DireccionTexto(elegida)
                    : Text(
                        cantidadDirecciones == 0
                            ? 'No hay ninguna dirección registrada. Agrega una para continuar.'
                            : 'Elige dónde entregar el pedido',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ],
          ),
          Wrap(
            alignment: WrapAlignment.end,
            children: [
              if (cantidadDirecciones > 1 ||
                  (elegida == null && cantidadDirecciones > 0))
                TextButton(
                  onPressed: onCambiar,
                  style: estilo,
                  child: Text(elegida == null ? 'Elegir' : 'Cambiar'),
                ),
              TextButton(
                onPressed: onAgregar,
                style: estilo,
                child: const Text('Agregar dirección'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Dirección, ciudad y referencias de una dirección del cliente.
class DireccionTexto extends StatelessWidget {
  final ClientAddress direccion;

  const DireccionTexto(this.direccion, {super.key});

  @override
  Widget build(BuildContext context) {
    final calle = direccion.direccion?.trim() ?? '';
    final suave = TextStyle(
      fontSize: 13,
      color: HomeEstilo.textoSuave(context),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          // Se puede registrar una dirección solo con el punto en el mapa
          calle.isNotEmpty
              ? calle
              : direccion.tienePunto
              ? 'Ubicación marcada en el mapa'
              : 'Dirección sin completar',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        for (final dato in [direccion.ciudad, direccion.observaciones])
          if (dato != null && dato.isNotEmpty) Text(dato, style: suave),
      ],
    );
  }
}
