import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/stock_notification_provider.dart';

/// Widget que escucha eventos de stock disponible
/// Se debe renderizar en un lugar siempre visible como en el layout principal
/// para que funcione globalmente
class StockNotificationListener extends StatefulWidget {
  const StockNotificationListener({super.key});

  @override
  State<StockNotificationListener> createState() =>
      _StockNotificationListenerState();
}

class _StockNotificationListenerState extends State<StockNotificationListener> {
  @override
  void initState() {
    super.initState();
    // Iniciar el listener cuando el widget se monta
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider =
          Provider.of<StockNotificationProvider>(context, listen: false);
      provider.startListening();
      debugPrint('✅ [StockNotificationListener] Iniciado');
    });
  }

  @override
  void dispose() {
    // Detener el listener cuando el widget se desmonta
    final provider =
        Provider.of<StockNotificationProvider>(context, listen: false);
    provider.stopListening();
    debugPrint('🛑 [StockNotificationListener] Detenido');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // El widget no renderiza nada, solo escucha eventos
    return const SizedBox.shrink();
  }
}
