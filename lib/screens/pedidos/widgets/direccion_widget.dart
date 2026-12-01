import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../models/models.dart';
import '../../../providers/providers.dart';
import '../../../config/config.dart';
import '../../../extensions/theme_extension.dart';
import '../../clients/direccion_form_screen_for_client.dart';

class DireccionWidget extends StatelessWidget {
  final BuildContext parentContext;
  final ClientAddress? direccionSeleccionada;
  final VoidCallback onMostrarSelectorDireccion;
  final Function(ClientAddress?) onDireccionChanged;
  final int cantidadDirecciones;

  const DireccionWidget({
    super.key,
    required this.parentContext,
    required this.direccionSeleccionada,
    required this.onMostrarSelectorDireccion,
    required this.onDireccionChanged,
    required this.cantidadDirecciones,
  });

  void _abrirFormularioDireccion() {
    final carritoProvider = parentContext.read<CarritoProvider>();
    final cliente = carritoProvider.clienteSeleccionado;

    if (cliente != null) {
      parentContext.read<NavigatorObserver>();
      Navigator.of(parentContext)
          .push(
            MaterialPageRoute(
              builder: (context) =>
                  DireccionFormScreenForClient(clientId: cliente.id),
            ),
          )
          .then((_) {
            onDireccionChanged(null);
          });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = parentContext.colorScheme;

    // SIN DIRECCIONES
    if (cantidadDirecciones == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Dirección de Entrega',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.warning_rounded,
                        color: colorScheme.error,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Sin dirección registrada',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onErrorContainer,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Registra una dirección para continuar',
                              style: TextStyle(
                                color: colorScheme.onErrorContainer,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _abrirFormularioDireccion,
                      icon: const Icon(Icons.add_location),
                      label: const Text('Registrar Dirección'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    // UNA DIRECCIÓN
    if (cantidadDirecciones == 1) {
      return const SizedBox.shrink();
    }

    // 2+ DIRECCIONES
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Dirección de Entrega',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 12),
        if (direccionSeleccionada == null)
          GestureDetector(
            onTap: onMostrarSelectorDireccion,
            child: Card(
              color: colorScheme.surfaceVariant,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      color: colorScheme.primary,
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Seleccionar dirección',
                        style: TextStyle(color: colorScheme.onSurfaceVariant),
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios,
                      size: 16,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          Column(
            children: [
              Card(
                color: colorScheme.surface,
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.location_on,
                            color: colorScheme.primary,
                            size: 28,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  direccionSeleccionada!.direccion ?? '',
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (direccionSeleccionada!.ciudad != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Ciudad: ${direccionSeleccionada!.ciudad}',
                                    style: TextStyle(
                                      color: colorScheme.onSurfaceVariant,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                      // Mostrar observaciones si existen
                      if (direccionSeleccionada!.observaciones != null &&
                          direccionSeleccionada!.observaciones!.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: colorScheme.primary.withValues(alpha: 0.3),
                              width: 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.notes,
                                    size: 16,
                                    color: colorScheme.onPrimaryContainer,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Observaciones',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                      color: colorScheme.onPrimaryContainer,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                direccionSeleccionada!.observaciones!,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: colorScheme.onPrimaryContainer,
                                  height: 1.4,
                                ),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onMostrarSelectorDireccion,
                      icon: const Icon(Icons.edit),
                      label: const Text('Cambiar Dirección'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _abrirFormularioDireccion,
                      icon: const Icon(Icons.add_location),
                      label: const Text('+Crear Dirección'),
                    ),
                  ),
                ],
              ),
            ],
          ),
      ],
    );
  }
}
