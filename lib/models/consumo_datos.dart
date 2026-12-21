import 'dart:math' as math;

/// Consumo de internet de la app en un día, en bytes
class ConsumoDia {
  final DateTime fecha;
  int movil;
  int wifi;
  int bajada;
  int subida;

  ConsumoDia(
    this.fecha, {
    this.movil = 0,
    this.wifi = 0,
    this.bajada = 0,
    this.subida = 0,
  });

  int get total => movil + wifi;
}

/// Historial diario y estimación de los megas que conviene tener por día.
///
/// La estimación suma datos móviles y WiFi: así indica lo que se gastaría
/// si el teléfono pasara todo el día sin WiFi.
class ConsumoDatos {
  /// 1 MB = 1.000.000 bytes
  static const int bytesPorMb = 1000000;

  /// Por debajo de esto se considera que la app no se usó ese día
  static const int minimoDiaConUso = 100000;

  /// Margen sobre el día de mayor consumo
  static const double margen = 1.2;

  /// Del más reciente (hoy) al más antiguo
  final List<ConsumoDia> dias;
  final bool movilConfiable;

  ConsumoDatos(this.dias, {this.movilConfiable = true});

  factory ConsumoDatos.desdeTramos(
    Iterable<Map<dynamic, dynamic>> tramos, {
    required DateTime ahora,
    required int cantidadDias,
    bool movilConfiable = true,
  }) {
    final dias = List.generate(
      cantidadDias,
      (i) => ConsumoDia(DateTime(ahora.year, ahora.month, ahora.day - i)),
    );
    final porFecha = {for (final d in dias) d.fecha: d};

    for (final t in tramos) {
      final inicio = DateTime.fromMillisecondsSinceEpoch(
        (t['inicio'] as num).toInt(),
      );
      final dia = porFecha[DateTime(inicio.year, inicio.month, inicio.day)];
      if (dia == null) continue;
      final bajada = (t['bajada'] as num).toInt();
      final subida = (t['subida'] as num).toInt();
      dia.bajada += bajada;
      dia.subida += subida;
      if (t['red'] == 'movil') {
        dia.movil += bajada + subida;
      } else {
        dia.wifi += bajada + subida;
      }
    }
    return ConsumoDatos(dias, movilConfiable: movilConfiable);
  }

  ConsumoDia get hoy => dias.first;

  /// Días ya terminados en los que se usó la app
  List<ConsumoDia> get diasCompletos =>
      dias.skip(1).where((d) => d.total >= minimoDiaConUso).toList();

  /// Días para estimar; mientras no haya uno terminado se usa el de hoy
  List<ConsumoDia> get _base {
    final completos = diasCompletos;
    if (completos.isNotEmpty) return completos;
    return hoy.total >= minimoDiaConUso ? [hoy] : [];
  }

  bool get hayDatos => _base.isNotEmpty;

  double get promedio {
    final base = _base;
    if (base.isEmpty) return 0;
    return base.fold<int>(0, (s, d) => s + d.total) / base.length;
  }

  int get maximo => _base.fold(0, (m, d) => math.max(m, d.total));

  /// MB sugeridos por día: el mayor consumo, o el de hoy si ya lo superó,
  /// más el margen y redondeado hacia arriba de 10 en 10.
  int get mbRecomendados {
    if (!hayDatos) return 0;
    final pico = math.max(maximo, hoy.total);
    return (pico * margen / bytesPorMb / 10).ceil() * 10;
  }

  static String formatear(num bytes) {
    final mb = bytes / bytesPorMb;
    if (mb >= 1000) return '${_decimal(mb / 1000, 2)} GB';
    return '${_decimal(mb, mb >= 100 ? 0 : 1)} MB';
  }

  static String _decimal(double v, int decimales) =>
      v.toStringAsFixed(decimales).replaceAll('.', ',');
}
