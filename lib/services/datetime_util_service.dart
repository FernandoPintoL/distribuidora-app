import 'package:flutter/material.dart';

/// Servicio de utilidades para manejo de fechas, horas y turnos
/// Contiene funciones puras sin efectos secundarios
class DateTimeUtilService {
  static const String TURNO_MORNING = 'MORNING';
  static const String TURNO_AFTERNOON = 'AFTERNOON';

  /// Obtener fechas disponibles (Hoy, Mañana, Lunes)
  static Map<String, DateTime> obtenerFechasDisponibles() {
    final DateTime now = DateTime.now();
    final DateTime hoy = DateTime(now.year, now.month, now.day);
    final DateTime manana = hoy.add(const Duration(days: 1));

    final Map<String, DateTime> fechas = {'Hoy': hoy};

    if (manana.weekday < 7) {
      fechas['Mañana'] = manana;
    } else if (manana.weekday == 7) {
      fechas['Lunes'] = hoy.add(const Duration(days: 2));
    }

    return fechas;
  }

  /// Verificar si la fecha es estándar (está en la lista de fechas disponibles)
  static bool esFechaEstandar(DateTime fecha) {
    final fechasDisponibles = obtenerFechasDisponibles();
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

    final dias = [
      'Lunes',
      'Martes',
      'Miércoles',
      'Jueves',
      'Viernes',
      'Sábado',
      'Domingo',
    ];

    final diaSemana = dias[fecha.weekday - 1];
    final dia = fecha.day;
    final mes = meses[fecha.month - 1];
    final anio = fecha.year;

    return '$diaSemana, $dia de $mes de $anio';
  }
}
