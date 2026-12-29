import 'package:flutter/foundation.dart';
import 'api_service.dart';

/// Días en los que la distribuidora no entrega, con su motivo (puede ser null).
///
/// Solo sirve para no ofrecerlos: quien rechaza la fecha es el servidor.
class DiasBloqueados {
  final Map<DateTime, String?> _dias;

  const DiasBloqueados([this._dias = const {}]);

  factory DiasBloqueados.fromJson(dynamic datos) {
    final lista = datos is Map ? datos['data'] : null;
    return DiasBloqueados({
      for (final d in lista is List ? lista : const [])
        if (d is Map)
          if (DateTime.tryParse('${d['fecha']}') case final fecha?)
            _dia(fecha): d['motivo'] as String?,
    });
  }

  static DateTime _dia(DateTime f) => DateTime(f.year, f.month, f.day);

  bool contiene(DateTime fecha) => _dias.containsKey(_dia(fecha));

  String? motivo(DateTime fecha) => _dias[_dia(fecha)];

  /// Primer día con entregas, desde [fecha] inclusive.
  DateTime siguienteLibre(DateTime fecha) {
    var dia = _dia(fecha);
    while (_dias.containsKey(dia)) {
      dia = DateTime(dia.year, dia.month, dia.day + 1);
    }
    return dia;
  }
}

class DiasBloqueadosService {
  final ApiService _apiService = ApiService();

  /// Vacío si no se pudo cargar: el servidor valida igual al enviar.
  Future<DiasBloqueados> obtener() async {
    try {
      final response = await _apiService.get('/dias-bloqueados-entrega');
      return DiasBloqueados.fromJson(response.data);
    } catch (e) {
      debugPrint('⚠️ No se pudieron cargar los días sin entrega: $e');
      return const DiasBloqueados();
    }
  }
}
