import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Camino por calles desde el almacén a una o varias ventas.
class Recorrido {
  final LatLng salida;
  final List<LatLng> camino;
  final int metros;
  final int segundos;

  /// Pasa por varios lugares y vuelve al almacén.
  final bool idaVuelta;

  /// Ids de las ventas de cada parada, en el orden sugerido.
  final List<List<int>> paradas;

  const Recorrido({
    required this.salida,
    required this.camino,
    required this.metros,
    required this.segundos,
    required this.idaVuelta,
    required this.paradas,
  });

  factory Recorrido.fromJson(Map<String, dynamic> json) => Recorrido(
    salida: LatLng(
      (json['salida']['lat'] as num).toDouble(),
      (json['salida']['lng'] as num).toDouble(),
    ),
    camino: [
      for (final tramo in json['tramos'] as List) ...puntosDe(tramo as String),
    ],
    metros: (json['distancia_m'] as num).round(),
    segundos: (json['segundos'] as num).round(),
    idaVuelta: json['ida_vuelta'] as bool,
    paradas: [
      for (final parada in json['paradas'] as List)
        [...(parada as List).cast()],
    ],
  );

  String get distancia => distanciaTexto(metros);

  /// "850 m" o "12,3 km"
  static String distanciaTexto(int metros) => metros < 1000
      ? '$metros m'
      : '${(metros / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';

  /// "45 min" o "1 h 5 min"
  String get tiempo {
    final minutos = (segundos / 60).round().clamp(1, 1 << 30);
    return minutos < 60
        ? '$minutos min'
        : '${minutos ~/ 60} h ${minutos % 60} min';
  }

  /// Los puntos de una línea en el formato comprimido de Google.
  static List<LatLng> puntosDe(String linea) {
    final puntos = <LatLng>[];
    var i = 0, lat = 0, lng = 0;
    int siguiente() {
      var valor = 0, corrido = 0, byte = 0;
      do {
        byte = linea.codeUnitAt(i++) - 63;
        valor |= (byte & 0x1f) << corrido;
        corrido += 5;
      } while (byte >= 0x20);
      return valor.isOdd ? ~(valor >> 1) : valor >> 1;
    }

    while (i < linea.length) {
      lat += siguiente();
      lng += siguiente();
      puntos.add(LatLng(lat / 1e5, lng / 1e5));
    }
    return puntos;
  }
}
