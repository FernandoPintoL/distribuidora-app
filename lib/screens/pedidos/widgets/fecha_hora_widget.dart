import 'package:flutter/material.dart';
import '../../../services/datetime_util_service.dart';
import '../../cliente/widgets/home/home_estilo.dart';
import 'resumen_piezas.dart';

/// Día y hora de entrega. Lo que ya pasó no se puede elegir.
class FechaHoraWidget extends StatelessWidget {
  final DateTime fecha;

  /// Horario elegido; null = todavía ninguno.
  final TimeOfDay? inicio;
  final TimeOfDay? fin;

  /// El preventista puede elegir cualquier fecha.
  final bool permitirOtraFecha;
  final ValueChanged<DateTime> onFecha;
  final ValueChanged<int> onHora;
  final VoidCallback onOtraFecha;

  const FechaHoraWidget({
    super.key,
    required this.fecha,
    required this.inicio,
    required this.fin,
    required this.permitirOtraFecha,
    required this.onFecha,
    required this.onHora,
    required this.onOtraFecha,
  });

  static const _dias = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

  static String _corta(DateTime f) =>
      '${_dias[f.weekday - 1]} ${f.day}/${f.month}';

  static String _texto(TimeOfDay h) =>
      '${h.hour}:${h.minute.toString().padLeft(2, '0')}';

  /// Una proforma puede traer un horario que no es ninguno de los botones.
  bool get _esHoraExacta => inicio?.minute == 0 && inicio == fin;

  @override
  Widget build(BuildContext context) {
    final otraFecha = !DateTimeUtilService.esFechaEstandar(fecha);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (final (i, MapEntry(key: nombre, value: dia))
                in DateTimeUtilService.obtenerFechasDisponibles()
                    .entries
                    .indexed) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: ResumenOpcion(
                  titulo: nombre,
                  detalle: _corta(dia),
                  elegido: DateUtils.isSameDay(dia, fecha),
                  onTap: DateTimeUtilService.primeraHora(dia) == null
                      ? null
                      : () => onFecha(dia),
                ),
              ),
            ],
            if (permitirOtraFecha || otraFecha) ...[
              const SizedBox(width: 10),
              Expanded(
                child: ResumenOpcion(
                  titulo: 'Otra fecha',
                  detalle: otraFecha ? _corta(fecha) : 'Elegir',
                  elegido: otraFecha,
                  onTap: onOtraFecha,
                ),
              ),
            ],
          ],
        ),
        if (inicio != null && fin != null && !_esHoraExacta)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              inicio == fin
                  ? 'Horario pedido: ${_texto(inicio!)}'
                  : 'Horario pedido: ${_texto(inicio!)} a ${_texto(fin!)}',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: HomeEstilo.acento(context),
              ),
            ),
          ),
        _buildTurno(
          context,
          'Por la mañana',
          DateTimeUtilService.TURNO_MORNING,
        ),
        _buildTurno(
          context,
          'Por la tarde',
          DateTimeUtilService.TURNO_AFTERNOON,
        ),
      ],
    );
  }

  Widget _buildTurno(BuildContext context, String nombre, String turno) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 6),
          child: Text(
            nombre,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: HomeEstilo.textoSuave(context),
            ),
          ),
        ),
        Row(
          children: [
            for (final (i, h) in DateTimeUtilService.obtenerHorasDisponibles(
              turno,
            ).indexed) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: ResumenOpcion(
                  titulo: '$h:00',
                  elegido: _esHoraExacta && h == inicio?.hour,
                  onTap: DateTimeUtilService.horaDisponible(fecha, h)
                      ? () => onHora(h)
                      : null,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
