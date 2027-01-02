import 'dart:math' as math;
import 'package:distribuidora/models/models.dart';
import 'package:distribuidora/models/recorrido.dart';
import 'package:distribuidora/providers/providers.dart';
import 'package:distribuidora/screens/chofer/ventas_mapa_screen.dart';
import 'package:distribuidora/screens/chofer/widgets/prestamo_piezas.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';

class _Entregas extends EntregaProvider {
  @override
  Future<LatLng?> obtenerPuntoSalida() async => const LatLng(-18.95, -57.8);

  final pedidos = <int?>[];

  @override
  Future<ApiResponse<Recorrido>> obtenerRecorrido(
    int entregaId, {
    int? ventaId,
  }) async {
    pedidos.add(ventaId);
    return ApiResponse(
      success: true,
      message: '',
      data: Recorrido.fromJson({
        'salida': {'lat': -18.95, 'lng': -57.8},
        'ida_vuelta': ventaId == null,
        'distancia_m': 12340,
        'segundos': 3900,
        'tramos': ['_p~iF~ps|U_ulLnnqC_mqNvxq`@'],
        'paradas': [
          [ventaId ?? 2],
        ],
      }),
    );
  }
}

Venta _venta(int id, {bool atendida = false}) => Venta.fromJson({
  'id': id,
  'numero': 'VEN-$id',
  'total': 50,
  'cliente': {'id': id, 'nombre': 'Cliente $id'},
  'estado_logistica': {
    'id': 1,
    'codigo': atendida ? 'ENTREGADO' : 'EN_TRANSITO',
    'nombre': 'x',
  },
  'direccion_cliente': {
    'id': id,
    'direccion': 'Calle $id',
    'latitud': -18.9 - id / 100,
    'longitud': -57.8,
  },
});

void main() {
  dotenv.loadFromString(envString: 'BASE_URL=http://localhost');

  test('lee el camino comprimido de Google', () {
    expect(Recorrido.puntosDe('_p~iF~ps|U_ulLnnqC_mqNvxq`@'), const [
      LatLng(38.5, -120.2),
      LatLng(40.7, -120.95),
      LatLng(43.252, -126.453),
    ]);
  });

  test('el mapa abre donde entran todos los puntos', () {
    const pantalla = Size(360, 700);
    final varios = VentasMapaScreen.camaraPara(const [
      LatLng(-19, -57.8),
      LatLng(-18.9, -57.7),
    ], pantalla);
    expect(varios.target.latitude, closeTo(-18.95, 1e-9));
    expect(varios.target.longitude, closeTo(-57.75, 1e-9));
    // 0,1 grados ocupan menos que el ancho, y más de la mitad
    final pixeles = 0.1 / 360 * 256 * math.pow(2, varios.zoom);
    expect(pixeles, inInclusiveRange(180, 360));

    final uno = VentasMapaScreen.camaraPara(const [LatLng(-19, -57)], pantalla);
    expect(uno.zoom, 16);
  });

  testWidgets('muestra el recorrido completo y a una venta', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final servicio = _Entregas();
    Future<void> esperar() async {
      // Los iconos se dibujan fuera del reloj de la prueba
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump(const Duration(seconds: 6));
    }

    // El teléfono está al norte, junto al cliente 2
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter.baseflow.com/geolocator'),
      (llamada) async => switch (llamada.method) {
        'isLocationServiceEnabled' => true,
        'checkPermission' => 2,
        'getCurrentPosition' => {'latitude': -18.9, 'longitude': -57.8},
        _ => null,
      },
    );
    await tester.pumpWidget(
      ChangeNotifierProvider<EntregaProvider>(
        create: (_) => servicio,
        child: MaterialApp(
          home: VentasMapaScreen(
            entregaId: 7,
            ventas: [_venta(1, atendida: true), _venta(2), _venta(3)],
          ),
        ),
      ),
    );
    await esperar();
    GoogleMap mapa() => tester.widget(find.byType(GoogleMap));
    expect(mapa().markers, hasLength(3));

    await tester.tap(find.text('Ver recorrido de las que faltan (2)'));
    await esperar();
    expect(servicio.pedidos, [null]);
    expect(find.text('12,3 km · 1 h 5 min'), findsOneWidget);
    expect(mapa().polylines.single.points, hasLength(3));
    expect(mapa().markers, hasLength(4)); // con el almacén

    mapa().markers.firstWhere((m) => m.markerId.value == 'venta_3').onTap!();
    await tester.pump();
    expect(find.text('Cliente 3'), findsOneWidget);
    await tester.tap(find.text('Cómo llegar desde el almacén'));
    await esperar();
    expect(servicio.pedidos, [null, 3]);
    expect(find.text('Desde el almacén, solo ida'), findsOneWidget);

    // Con foto o iniciales
    expect(find.byType(PrestamoFoto), findsOneWidget);

    await tester.tap(find.byTooltip('Ocultar recorrido'));
    await esperar();
    expect(mapa().polylines, isEmpty);
    expect(mapa().markers, hasLength(3));

    // Por cercanía: solo las que faltan, y cambia según desde dónde
    double x(String nombre) => tester.getTopLeft(find.text(nombre).first).dx;
    await tester.tap(find.text('Cerca del almacén'));
    await esperar();
    expect(find.text('Cliente 1'), findsNothing);
    expect(x('Cliente 3'), lessThan(x('Cliente 2')));
    expect(find.text('a 2,2 km'), findsOneWidget);
    expect(mapa().markers, hasLength(4)); // con el almacén

    await tester.ensureVisible(find.text('Cerca de mí'));
    await tester.tap(find.text('Cerca de mí'));
    await esperar();
    expect(x('Cliente 2'), lessThan(x('Cliente 3')));
    expect(mapa().markers, hasLength(3));

    // Tocarlo de nuevo quita el orden
    await tester.ensureVisible(find.text('Cerca de mí'));
    await tester.tap(find.text('Cerca de mí'));
    await esperar();
    expect(find.text('Cliente 2'), findsNothing);
    // Sin mapa nativo en las pruebas
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
}
