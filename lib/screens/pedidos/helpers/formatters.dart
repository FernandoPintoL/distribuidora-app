import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// ✅ HELPERS: Formateo de fechas, horas y colores
class PedidosFormatters {
  /// Formatear fecha a formato "dd/MM/yy"
  static String formatearFecha(DateTime fecha) {
    return DateFormat('dd/MM/yy').format(fecha);
  }

  /// Formatear fecha a formato "dd MMM yyyy" (ej: 27 Feb 2026)
  static String formatearFechaLarga(DateTime fecha) {
    final formatter = DateFormat('dd MMM yyyy', 'es_ES');
    return formatter.format(fecha);
  }

  /// Formatear hora a formato "HH:mm"
  static String formatearHora(DateTime fecha) {
    final formatter = DateFormat('HH:mm', 'es_ES');
    return formatter.format(fecha);
  }

  /// Día como se diría: "hoy", "mañana", "28/12" (con el año si es otro)
  static String dia(DateTime fecha) {
    final local = DateUtils.dateOnly(fecha.toLocal());
    final hoy = DateUtils.dateOnly(DateTime.now());
    if (local == hoy) return 'hoy';
    if (local == DateTime(hoy.year, hoy.month, hoy.day + 1)) return 'mañana';
    if (local == DateTime(hoy.year, hoy.month, hoy.day - 1)) return 'ayer';
    return DateFormat(
      local.year == hoy.year ? 'dd/MM' : 'dd/MM/yyyy',
    ).format(local);
  }

  /// "Mañana, 15:00"
  static String cuando(DateTime fecha, String? hora) =>
      '${toBeginningOfSentenceCase(dia(fecha))}'
      '${hora != null && hora.length >= 5 ? ', ${hora.substring(0, 5)}' : ''}';

  /// "hoy", o "09/12 a hoy"
  static String rango(DateTimeRange rango) =>
      DateUtils.isSameDay(rango.start, rango.end)
      ? dia(rango.start)
      : '${dia(rango.start)} a ${dia(rango.end)}';

  /// Convertir hex string (#RRGGBB o RRGGBB) a Color
  static Color hexToColor(String hexString) {
    final buffer = StringBuffer();
    if (hexString.length == 6 || hexString.length == 7) {
      buffer.write('ff');
      buffer.write(hexString.replaceFirst('#', ''));
    } else if (hexString.length == 8 || hexString.length == 9) {
      buffer.write(hexString.replaceFirst('#', ''));
    } else {
      return Colors.grey; // Fallback
    }
    return Color(int.parse(buffer.toString(), radix: 16));
  }
}
