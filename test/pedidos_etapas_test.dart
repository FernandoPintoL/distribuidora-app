import 'package:distribuidora/models/models.dart';
import 'package:distribuidora/providers/providers.dart';
import 'package:distribuidora/screens/pedidos/widgets/pedidos_filtros.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Estados extends EstadosProvider {
  @override
  ProformaStats? get stats => ProformaStats.fromJson({
    'total': 7,
    for (final vacio in [
      'por_estado',
      'montos_por_estado',
      'por_canal',
      'alertas',
    ])
      vacio: <String, dynamic>{},
    'por_etapa': {'en_transito': 4, 'entregado': 3},
  });
}

void main() {
  dotenv.loadFromString(envString: 'BASE_URL=http://localhost');

  Future<void> montar(
    WidgetTester tester, {
    required bool paraCliente,
    ValueChanged<String?>? onElegir,
  }) => tester.pumpWidget(
    MaterialApp(
      home: ChangeNotifierProvider<EstadosProvider>(
        create: (_) => _Estados(),
        child: Scaffold(
          body: PedidosEstados(
            elegido: null,
            conTotales: true,
            paraCliente: paraCliente,
            onElegir: onElegir ?? (_) {},
          ),
        ),
      ),
    ),
  );

  testWidgets('el cliente filtra por las etapas del recorrido', (tester) async {
    String? elegida;
    await montar(tester, paraCliente: true, onElegir: (e) => elegida = e);
    for (final etapa in EtapaPedido.values) {
      expect(find.text(etapa.nombre), findsOneWidget);
    }
    expect(find.text('4'), findsOneWidget);

    await tester.ensureVisible(find.text('En tránsito'));
    await tester.tap(find.text('En tránsito'));
    expect(elegida, 'en_transito');
    expect(EtapaPedido.es(elegida!), isTrue);
  });

  testWidgets('el personal conserva sus estados', (tester) async {
    await montar(tester, paraCliente: false);
    expect(find.text('En tránsito'), findsNothing);
    expect(EtapaPedido.es('PENDIENTE'), isFalse);
  });
}
