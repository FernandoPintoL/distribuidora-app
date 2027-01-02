import 'package:distribuidora/models/models.dart';
import 'package:distribuidora/providers/providers.dart';
import 'package:distribuidora/screens/chofer/entregas_asignadas_screen.dart';
import 'package:distribuidora/services/pedido_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Entregas extends EntregaProvider {
  final int anteriores;
  final consultas = <FiltroEntregas>[];
  _Entregas(this.anteriores);

  @override
  Future<PersonasParaFiltrar?> personasParaFiltrar() async => null;

  @override
  Future<ApiResponse<PaginaEntregas>> obtenerEntregas(
    FiltroEntregas filtro,
  ) async {
    final cuenta = filtro.porPagina == 1;
    if (!cuenta) consultas.add(filtro);
    return ApiResponse(
      success: true,
      message: '',
      data: (
        entregas: <Entrega>[],
        total: cuenta ? anteriores : 0,
        hayMas: false,
      ),
    );
  }
}

class _Estados extends EstadoLogisticoProvider {
  @override
  Future<bool> obtenerTodosLosEstados() async => true;
}

class _Localidades extends LocalidadProvider {
  @override
  Future<bool> obtenerLocalidades() async => true;
}

void main() {
  dotenv.loadFromString(envString: 'BASE_URL=http://localhost');
  final hoy = DateUtils.dateOnly(DateTime.now());
  DateTime dia(int dias) => DateUtils.addDaysToDate(hoy, dias);
  late _Entregas servicio;

  Future<void> abrir(WidgetTester tester, {int anteriores = 0}) async {
    // Un celular angosto
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    servicio = _Entregas(anteriores);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<EntregaProvider>(create: (_) => servicio),
          ChangeNotifierProvider<EstadoLogisticoProvider>(
            create: (_) => _Estados(),
          ),
          ChangeNotifierProvider<LocalidadProvider>(
            create: (_) => _Localidades(),
          ),
        ],
        child: const MaterialApp(home: EntregasAsignadasScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  void espera({DateTime? desde, DateTime? hasta, String? estado}) {
    final f = servicio.consultas.last;
    expect((f.desde, f.hasta, f.estado), (desde, hasta, estado));
  }

  testWidgets('empieza con todas las de hoy', (tester) async {
    await abrir(tester);
    expect(servicio.consultas, hasLength(1));
    espera(desde: hoy, hasta: hoy);
    expect(find.text('Sin entregas para hoy'), findsOneWidget);
    expect(find.text('Quitar filtros'), findsNothing);
    expect(find.textContaining('días anteriores'), findsNothing);

    await tester.tap(find.text('Ver las que están en curso'));
    await tester.pumpAndSettle();
    espera(estado: FiltroEntregas.enCurso);
    await tester.tap(find.text('Quitar filtros').first);
    await tester.pumpAndSettle();
    espera(desde: hoy, hasta: hoy);
  });

  testWidgets('avisa de las que quedaron de días anteriores', (tester) async {
    await abrir(tester, anteriores: 4);
    await tester.tap(find.text('4 en curso de días anteriores'));
    await tester.pumpAndSettle();
    espera(desde: dia(-7), hasta: dia(-1), estado: FiltroEntregas.enCurso);
    expect(find.text('4 en curso de días anteriores'), findsNothing);
  });

  testWidgets('el estado respeta la fecha y buscar mira todos los días', (
    tester,
  ) async {
    await abrir(tester);
    await tester.tap(find.text('Ayer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('En curso'));
    await tester.pumpAndSettle();
    espera(desde: dia(-1), hasta: dia(-1), estado: FiltroEntregas.enCurso);

    await tester.tap(find.text('Quitar filtros').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ana');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    espera();
    expect(servicio.consultas.last.busqueda, 'ana');
  });

  testWidgets('los demás filtros se abren con el botón; recargar repite', (
    tester,
  ) async {
    await abrir(tester);
    expect(find.text('Localidad'), findsNothing);
    await tester.tap(find.byTooltip('Más filtros'));
    await tester.pumpAndSettle();
    expect(find.text('Localidad'), findsOneWidget);
    expect(find.text('Preventista'), findsOneWidget);
    await tester.tap(find.byTooltip('Recargar'));
    await tester.pumpAndSettle();
    expect(servicio.consultas, hasLength(2));
    espera(desde: hoy, hasta: hoy);
  });
}
