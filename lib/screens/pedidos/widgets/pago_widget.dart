import 'package:flutter/material.dart';
import '../../../models/models.dart';
import '../../cliente/widgets/home/home_estilo.dart';

/// Políticas de pago que entiende el servidor.
class PoliticaPago {
  PoliticaPago._();

  static const anticipado = 'ANTICIPADO_100';
  static const medioMedio = 'MEDIO_MEDIO';
  static const contraEntrega = 'CONTRA_ENTREGA';
  static const credito = 'CREDITO';

  static const nombres = {
    contraEntrega: 'Pago contra entrega',
    credito: 'A crédito',
    medioMedio: 'Mitad ahora y mitad al recibir',
    anticipado: 'Pago anticipado',
  };
}

/// Cómo se paga el pedido. El crédito solo aparece si el cliente lo tiene.
class PagoWidget extends StatelessWidget {
  final Client? cliente;
  final String politica;

  /// La que traía la proforma al editarla; null en un pedido nuevo.
  final String? politicaOriginal;
  final bool esPreventista;
  final ValueChanged<String> onPolitica;

  const PagoWidget({
    super.key,
    required this.cliente,
    required this.politica,
    this.politicaOriginal,
    required this.esPreventista,
    required this.onPolitica,
  });

  static String _bs(double? monto) => 'Bs ${(monto ?? 0).toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    final tieneCredito = cliente?.puedeTenerCredito ?? false;
    // Al editar una proforma puede venir otra política: se muestra para no
    // cambiarla sin que se note.
    final opciones = {
      PoliticaPago.contraEntrega,
      if (tieneCredito) PoliticaPago.credito,
      ?politicaOriginal,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Material(
          color: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(HomeEstilo.radio),
            side: BorderSide(color: HomeEstilo.borde(context)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (i, opcion) in opciones.indexed) ...[
                if (i > 0) Divider(height: 1, color: HomeEstilo.borde(context)),
                _buildOpcion(context, opcion, tieneCredito),
              ],
            ],
          ),
        ),
        if (esPreventista && cliente != null && !tieneCredito)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Este cliente no tiene crédito habilitado',
              style: TextStyle(
                fontSize: 13,
                color: HomeEstilo.textoSuave(context),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildOpcion(BuildContext context, String opcion, bool tieneCredito) {
    final elegido = opcion == politica;
    final suave = HomeEstilo.textoSuave(context);
    final conDatos = opcion == PoliticaPago.credito && tieneCredito;

    return InkWell(
      onTap: () => onPolitica(opcion),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              elegido ? Icons.radio_button_checked : Icons.radio_button_off,
              color: elegido ? HomeEstilo.acento(context) : suave,
              semanticLabel: elegido ? 'Elegido' : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      PoliticaPago.nombres[opcion] ?? opcion,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (conDatos) ...[
                    const SizedBox(height: 4),
                    _buildDato(
                      context,
                      'Disponible',
                      (cliente!.limiteCredito ?? 0) <= 0
                          ? 'Sin límite'
                          : '${_bs(cliente!.creditoDisponible ?? cliente!.limiteCredito)}'
                                ' de ${_bs(cliente!.limiteCredito)}',
                    ),
                    _buildDato(
                      context,
                      'Deudas activas',
                      _bs(cliente!.cuentasPorCobrarActivas),
                    ),
                    _buildDato(
                      context,
                      'Deudas por aprobar',
                      _bs(cliente!.cuentasPorCobrarPorAprobar),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDato(BuildContext context, String nombre, String valor) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Wrap(
        spacing: 6,
        children: [
          Text(
            nombre,
            style: TextStyle(
              fontSize: 13,
              color: HomeEstilo.textoSuave(context),
            ),
          ),
          Text(
            valor,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
