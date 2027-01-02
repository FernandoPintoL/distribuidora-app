import 'dart:async';

import 'package:distribuidora/models/models.dart';
import 'package:distribuidora/models/producto_agrupado.dart';
import 'package:distribuidora/providers/providers.dart';
import 'package:distribuidora/screens/chofer/entrega_detalle_screen.dart';
import 'package:distribuidora/widgets/splash_carga.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:provider/provider.dart';

class _Entregas extends EntregaProvider {
  @override
  Future<LatLng?> obtenerPuntoSalida() async => const LatLng(-19, -57.8);

  final Map<String, dynamic> datos;
  int productos = 0;
  final salida = Completer<bool>();

  @override
  Future<bool> confirmarCargoCompleto(int entregaId) => salida.future;

  _Entregas(this.datos);

  @override
  Entrega? get entregaActual => Entrega.fromJson(datos);

  @override
  Future<bool> obtenerEntrega(int entregaId) async => true;

  @override
  Future<ApiResponse<VentasEntrega>> obtenerVentasResumidas(int id) async =>
      ApiResponse(
        success: true,
        message: '',
        data: (
          ventas: entregaActual!.ventas,
          cobros: (efectivo: 50, qr: 0, pendiente: 0, rechazado: 0),
        ),
      );

  @override
  Future<ApiResponse<ProductosAgrupados>> obtenerProductosAgrupados(
    int entregaId,
  ) async {
    productos++;
    return ApiResponse(success: false, message: 'sin red');
  }
}

Map<String, dynamic> _venta(int id, String estado) => {
  'id': id,
  'numero': 'VEN-$id',
  'total': 50,
  'cliente': {'id': id, 'nombre': 'Cliente $id'},
  'estado_logistica': {'id': 1, 'codigo': estado, 'nombre': estado},
  'direccion_cliente': {
    'id': id,
    'direccion': 'Calle $id',
    'latitud': -18.9,
    'longitud': -57.8,
  },
};

/// Los iconos del recorrido, por lo que lee el lector de pantalla.
Finder _paso(String lectura) =>
    find.byWidgetPredicate((w) => w is Icon && w.semanticLabel == lectura);

void main() {
  dotenv.loadFromString(envString: 'BASE_URL=http://localhost');
  late _Entregas servicio;
  final asignada = DateTime(2025, 12, 24, 7, 30);
  final salida = DateTime(2025, 12, 24, 8, 5);
  final cierre = DateTime(2025, 12, 24, 17, 40);

  Future<void> abrir(
    WidgetTester tester,
    String estado, {
    List<Map<String, dynamic>> ventas = const [],
    bool soloLectura = false,
  }) async {
    // Un celular angosto
    tester.view.physicalSize = const Size(320, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final salio = const {'EN_TRANSITO', 'ENTREGADO'}.contains(estado);
    servicio = _Entregas({
      'id': 7,
      'estado': estado,
      'solo_lectura': soloLectura,
      'fecha_asignacion': asignada.toIso8601String(),
      if (estado == 'ENTREGADO') 'fecha_entrega': cierre.toIso8601String(),
      'historial_estados': [
        if (salio)
          {
            'id': 1,
            'entrega_id': 7,
            'estado_anterior': 'PREPARACION_CARGA',
            'estado_nuevo': 'EN_TRANSITO',
            'created_at': salida.toIso8601String(),
          },
      ],
      'ventas': ventas,
    });
    await tester.pumpWidget(
      ChangeNotifierProvider<EntregaProvider>(
        create: (_) => servicio,
        child: const MaterialApp(home: EntregaDetalleScreen(entregaId: 7)),
      ),
    );
    // Mientras carga, el camión
    expect(find.byType(SplashCarga), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(SplashCarga), findsNothing);
    // En todos los pasos y pestañas
    expect(
      find.text('Ver todas en el mapa'),
      ventas.isEmpty ? findsNothing : findsOneWidget,
    );
  }

  testWidgets('al cargar empieza por los productos', (tester) async {
    await abrir(
      tester,
      'PREPARACION_CARGA',
      ventas: [_venta(1, 'PREPARACION_CARGA')],
    );
    expect(servicio.productos, 1);
    // Recargar también vuelve a pedir los productos
    await tester.tap(find.byTooltip('Recargar'));
    await tester.pumpAndSettle();
    expect(servicio.productos, 2);
    expect(find.text('24 de diciembre, 07:30'), findsOneWidget);
    expect(_paso('Ahora'), findsOneWidget);
    expect(_paso('Falta'), findsNWidgets(2));
    expect(find.text('Cobros'), findsNothing);
    expect(find.text('Carga lista: salir a repartir'), findsOneWidget);
  });

  for (final bien in [true, false]) {
    testWidgets('al salir a repartir el camión dice qué hace ($bien)', (
      tester,
    ) async {
      await abrir(
        tester,
        'PREPARACION_CARGA',
        ventas: [
          _venta(1, 'PREPARACION_CARGA'),
          _venta(2, 'PREPARACION_CARGA'),
        ],
      );
      await tester.tap(find.text('Carga lista: salir a repartir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirmar'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(SplashCarga), findsOneWidget);
      expect(find.textContaining('Pasando las 2 ventas'), findsOneWidget);

      servicio.salida.complete(bien);
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.byType(SplashCarga), findsNothing);
      expect(
        find.text(
          bien
              ? 'Carga confirmada: ya puedes repartir'
              : 'No se pudo completar. Intenta de nuevo',
        ),
        findsOneWidget,
      );
    });
  }

  testWidgets('el preventista la ve sin poder gestionarla', (tester) async {
    await abrir(
      tester,
      'EN_TRANSITO',
      ventas: [_venta(1, 'EN_TRANSITO')],
      soloLectura: true,
    );
    expect(find.text('Cliente 1'), findsOneWidget);
    expect(find.text('Registrar entrega'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await abrir(
      tester,
      'LISTO_PARA_ENTREGA',
      ventas: [_venta(1, 'LISTO_PARA_ENTREGA')],
      soloLectura: true,
    );
    expect(find.text('Salir a repartir'), findsNothing);
  });

  testWidgets('en tránsito empieza por las ventas que faltan', (tester) async {
    await abrir(
      tester,
      'EN_TRANSITO',
      ventas: [_venta(1, 'ENTREGADO'), _venta(2, 'EN_TRANSITO')],
    );
    expect(find.text('24 de diciembre, 08:05'), findsOneWidget);
    expect(find.text('1 de 2 atendidas'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Cliente 2')).dy,
      lessThan(tester.getTopLeft(find.text('Cliente 1')).dy),
    );
    expect(find.text('Registrar entrega'), findsOneWidget);

    await tester.tap(find.text('Cobros'));
    await tester.pumpAndSettle();
    expect(find.text('Efectivo'), findsOneWidget);
    await tester.tap(find.text('Datos'));
    await tester.pumpAndSettle();
    expect(find.text('Sin vehículo asignado'), findsOneWidget);
  });

  testWidgets('ordena las que faltan por cercanía', (tester) async {
    // El teléfono está al norte; el almacén, al sur
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter.baseflow.com/geolocator'),
      (llamada) async => switch (llamada.method) {
        'isLocationServiceEnabled' => true,
        'checkPermission' => 2,
        'getCurrentPosition' => {'latitude': -18.9, 'longitude': -57.8},
        _ => null,
      },
    );
    Map<String, dynamic> en(int id, double? latitud) =>
        _venta(id, 'EN_TRANSITO')
          ..['direccion_cliente'] = {
            'id': id,
            'direccion': 'Calle $id',
            'latitud': latitud,
            'longitud': latitud == null ? null : -57.8,
          };
    await abrir(
      tester,
      'EN_TRANSITO',
      ventas: [en(1, null), en(2, -18.91), en(3, -18.98)],
    );
    void orden(List<int> ids) {
      final alturas = [
        for (final id in ids) tester.getTopLeft(find.text('Cliente $id')).dy,
      ];
      expect(alturas, [...alturas]..sort());
    }

    orden([1, 2, 3]);
    Future<void> tocar(String nombre) async {
      await tester.ensureVisible(find.text(nombre));
      await tester.tap(find.text(nombre));
      await tester.pumpAndSettle();
    }

    await tocar('Cerca del almacén');
    orden([3, 2, 1]);
    expect(find.text('A 2,2 km del almacén'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('1')).dy,
      lessThan(tester.getTopLeft(find.text('Cliente 3')).dy),
    );
    await tocar('Cerca de mí');
    orden([2, 3, 1]);
    expect(find.text('A 1,1 km de ti'), findsOneWidget);
    // Tocarlo de nuevo quita el orden
    await tocar('Cerca de mí');
    orden([1, 2, 3]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('cerrada muestra las tres horas', (tester) async {
    await abrir(tester, 'ENTREGADO', ventas: [_venta(1, 'ENTREGADO')]);
    expect(_paso('Hecho'), findsNWidgets(3));
    expect(find.text('24 de diciembre, 17:40'), findsOneWidget);
  });

  testWidgets('cancelada no muestra pasos', (tester) async {
    await abrir(tester, 'CANCELADA');
    expect(find.text('Entregada'), findsNothing);
    expect(find.text('Esta entrega no tiene ventas.'), findsOneWidget);
  });
}
