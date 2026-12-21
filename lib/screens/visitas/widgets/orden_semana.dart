import 'package:flutter/material.dart';
import '../../../models/models.dart';
import '../../cliente/widgets/home/home_estilo.dart';
import '../../pedidos/widgets/pedido_estado_etiqueta.dart';
import 'orden_piezas.dart';

/// Los siete días de la semana, con cuánto se avanzó en cada uno.
class OrdenSemana extends StatelessWidget {
  final SemanaOrdenDelDia semana;
  final DateTime hoy;
  final ValueChanged<DateTime> onElegir;

  const OrdenSemana({
    super.key,
    required this.semana,
    required this.hoy,
    required this.onElegir,
  });

  @override
  Widget build(BuildContext context) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
    children: [
      for (final dia in semana.dias)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _buildDia(context, dia),
        ),
    ],
  );

  Widget _buildDia(BuildContext context, DiaSemanaResumen dia) {
    final fecha = DateTime.parse(dia.fecha);
    final esHoy = DateUtils.isSameDay(fecha, hoy);
    final gris = HomeEstilo.textoSuave(context);
    final suave = TextStyle(fontSize: 13, color: gris);

    return Material(
      color: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(HomeEstilo.radio),
        side: esHoy
            ? BorderSide(color: HomeEstilo.acento(context), width: 1.5)
            : BorderSide(color: HomeEstilo.borde(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onElegir(fecha),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          dia.diaSemana,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(diaMes(fecha), style: suave),
                        if (esHoy) const EstadoEtiqueta('Hoy', '#2563EB'),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: gris),
                ],
              ),
              const SizedBox(height: 8),
              if (dia.totalClientes == 0)
                Text('Sin clientes para visitar', style: suave)
              else ...[
                AvanceVisitas(hechas: dia.visitados, total: dia.totalClientes),
                const SizedBox(height: 8),
                Text(
                  '${dia.visitados} de ${dia.totalClientes} visitados'
                  '${dia.pendientes > 0 ? ' · faltan ${dia.pendientes}' : ''}',
                  style: suave,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
