import 'package:flutter/material.dart';
import 'dias_bloqueados_service.dart';

/// Servicio de utilidades para manejo de fechas, horas y turnos
/// Contiene funciones puras sin efectos secundarios
class DateTimeUtilService {
  static const String TURNO_MORNING = 'MORNING';
  static const String TURNO_AFTERNOON = 'AFTERNOON';

  static const _diasSemana = [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ];

  /// Fechas que se ofrecen en el pedido: hoy y el siguiente día con entregas.
  /// Qué días no hay entregas (domingos incluidos) se decide en el panel
  /// "Días bloqueados" de la web, nunca aquí.
  static Map<String, DateTime> obtenerFechasParaEntrega(
    DiasBloqueados bloqueados, {
    DateTime? ahora,
  }) {
    final now = ahora ?? DateTime.now();
    final manana = DateTime(now.year, now.month, now.day + 1);
    final siguiente = bloqueados.siguienteLibre(manana);
    return {
      'Hoy': DateTime(now.year, now.month, now.day),
      siguiente == manana ? 'Mañana' : _diasSemana[siguiente.weekday - 1]:
          siguiente,
    };
  }

  /// Verificar si la fecha es estándar (está en la lista de fechas disponibles)
  static bool esFechaEstandar(
    DateTime fecha, [
    DiasBloqueados bloqueados = const DiasBloqueados(),
  ]) {
    final fechasDisponibles = obtenerFechasParaEntrega(bloqueados);
    return fechasDisponibles.values.any(
      (f) =>
          f.year == fecha.year && f.month == fecha.month && f.day == fecha.day,
    );
  }

  /// Obtener rango de horas según turno
  /// - MORNING: 8:00-12:00
  /// - AFTERNOON: 14:00-18:00
  static List<int> obtenerHorasDisponibles(String turno) {
    if (turno == TURNO_MORNING) {
      return [8, 9, 10, 11, 12];
    } else {
      return [14, 15, 16, 17, 18];
    }
  }

  /// Si se puede entregar ese día a esa hora: hoy, solo las que faltan.
  static bool horaDisponible(DateTime fecha, int hora) {
    final ahora = DateTime.now();
    return !DateUtils.isSameDay(fecha, ahora) || hora > ahora.hour;
  }

  /// Primera hora de entrega que queda libre ese día, o null si no queda.
  static int? primeraHora(DateTime fecha) {
    for (final turno in [TURNO_MORNING, TURNO_AFTERNOON]) {
      for (final hora in obtenerHorasDisponibles(turno)) {
        if (horaDisponible(fecha, hora)) return hora;
      }
    }
    return null;
  }

  /// Formatear fecha a formato legible
  /// Ejemplo: "Martes, 10 de Junio de 2026"
  static String formatearFecha(DateTime fecha) {
    final meses = [
      'Enero',
      'Febrero',
      'Marzo',
      'Abril',
      'Mayo',
      'Junio',
      'Julio',
      'Agosto',
      'Septiembre',
      'Octubre',
      'Noviembre',
      'Diciembre',
    ];

    final diaSemana = _diasSemana[fecha.weekday - 1];
    final dia = fecha.day;
    final mes = meses[fecha.month - 1];
    final anio = fecha.year;

    return '$diaSemana, $dia de $mes de $anio';
  }
}
