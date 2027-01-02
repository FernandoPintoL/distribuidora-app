import 'package:flutter/widgets.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'dart:async';
import '../models/entrega.dart';
import '../models/estadisticas_chofer.dart';
import '../models/api_response.dart';
import '../models/producto_agrupado.dart';
import '../models/recorrido.dart';
import '../services/entrega_service.dart';
import '../services/local_notification_service.dart';
import '../services/pedido_service.dart' show PersonasParaFiltrar;
import '../services/websocket_service.dart';

/// EntregaProvider - Fase 5/6: Sincronización de Entregas y SLA
///
/// RESPONSABILIDADES:
/// ✓ Gestionar estado de entregas (lista y detalle)
/// ✓ Sincronizar cambios de estado automáticamente vía WebSocket
/// ✓ Mantener datos SLA (fechaEntregaComprometida, ventanaEntrega*)
/// ✓ Notificar cambios en tiempo real a la UI
/// ✓ Manejar carga de ventas (FASE 2)
/// ✓ Iniciar tracking de GPS (FASE 4)
///
/// CICLO DE VIDA SLA:
/// - obtenerEntrega() carga todos los datos incluyendo SLA
/// - WebSocket eventos actualizan automáticamente el estado
/// - _actualizarEntregaActual() sincroniza el modelo con nuevos datos SLA
/// - UI escucha cambios y reflejan SLA visuales (widgets)
class EntregaProvider with ChangeNotifier {
  final EntregaService _entregaService = EntregaService();
  final LocalNotificationService _notificationService =
      LocalNotificationService();
  final WebSocketService _webSocketService = WebSocketService();

  List<Entrega> _entregas = [];
  Entrega? _entregaActual;
  EstadisticasChofer? _estadisticas;
  List<EntregaEstadoHistorial> _historialEstados = [];

  bool _isLoading = false;
  String? _errorMessage;

  /// Override notifyListeners para debug
  @override
  void notifyListeners() {
    debugPrint(
      '👂 [NOTIFY_LISTENERS] LLAMADO - isLoading=$_isLoading, entregas.length=${_entregas.length}, entregaActual=${_entregaActual?.id}',
    );
    if (_entregas.isNotEmpty) {
      debugPrint(
        '👂 [NOTIFY_LISTENERS] Primera entrega: ${_entregas.first.numeroEntrega}',
      );
    }
    super.notifyListeners();
    debugPrint('👂 [NOTIFY_LISTENERS] COMPLETADO');
  }

  // WebSocket subscriptions
  StreamSubscription? _entregaSubscription;
  StreamSubscription? _cargoSubscription;
  StreamSubscription?
  _ventaSubscription; // ✅ NUEVO: Para sincronizar estado de ventas

  // Getters
  List<Entrega> get entregas => _entregas;
  Entrega? get entregaActual => _entregaActual;
  EstadisticasChofer? get estadisticas => _estadisticas;
  List<EntregaEstadoHistorial> get historialEstados => _historialEstados;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Una página de entregas; cada pantalla guarda las que muestra.
  Future<ApiResponse<PaginaEntregas>> obtenerEntregas(FiltroEntregas filtro) =>
      _entregaService.obtenerEntregas(filtro);

  Future<ApiResponse<Recorrido>> obtenerRecorrido(
    int entregaId, {
    int? ventaId,
  }) => _entregaService.obtenerRecorrido(entregaId, ventaId: ventaId);

  Future<LatLng?> obtenerPuntoSalida() => _entregaService.obtenerPuntoSalida();

  Future<PersonasParaFiltrar?> personasParaFiltrar() =>
      _entregaService.getPersonasFiltro();

  // ✅ NUEVO: Obtener estadísticas rápidas (optimizado para dashboard)
  Future<bool> obtenerEstadisticas() async {
    try {
      debugPrint('📊 [ESTADISTICAS] Iniciando carga de estadísticas');

      final response = await _entregaService.obtenerEstadisticas();

      if (response.success && response.data != null) {
        _estadisticas = response.data;
        _errorMessage = null;

        debugPrint(
          '✅ [ESTADISTICAS] Estadísticas cargadas: ${_estadisticas?.totalEntregas} entregas',
        );
        debugPrint(
          '✅ [ESTADISTICAS] Valores: preparacion=${_estadisticas?.entregasEnPreparacion}, listas=${_estadisticas?.entregasListasEntrega}, ruta=${_estadisticas?.entregasEnRuta}, entregadas=${_estadisticas?.entregasEntregadas}',
        );

        // ✅ Llamar notifyListeners() directamente SIN postFrameCallback
        debugPrint('📢 [ESTADISTICAS] Llamando notifyListeners() ahora mismo');
        notifyListeners();
        debugPrint('📢 [ESTADISTICAS] notifyListeners() completado');

        // Configurar listener de WebSocket para actualizaciones en tiempo real
        _setupStatsWebSocketListener();

        return true;
      } else {
        _errorMessage = response.message;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
        return false;
      }
    } catch (e) {
      _errorMessage = 'Error al obtener estadísticas: ${e.toString()}';
      debugPrint('❌ [ESTADISTICAS] Error: $_errorMessage');
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
      return false;
    }
  }

  // ✅ NUEVO: Escuchar eventos de WebSocket para actualizaciones de estadísticas
  void _setupStatsWebSocketListener() {
    // Escuchar evento de estadísticas actualizadas
    _webSocketService.on('estadisticas:actualizadas', (data) {
      debugPrint('📊 [WS_STATS] Evento recibido: $data');

      if (data is Map<String, dynamic>) {
        // Actualizar estadísticas locales
        _estadisticas = EstadisticasChofer.fromJson(data);

        debugPrint(
          '✅ [WS_STATS] Estadísticas actualizadas: ${_estadisticas?.totalEntregas} entregas',
        );

        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
      }
    });
  }

  // Obtener detalle de una entrega
  Future<bool> obtenerEntrega(int entregaId) async {
    debugPrint('🔄 [OBTENER_ENTREGA] Iniciando carga de entrega #$entregaId');
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final response = await _entregaService.obtenerEntrega(entregaId);

      if (response.success && response.data != null) {
        _entregaActual = response.data;
        _errorMessage = null;
        notifyListeners();
        return true;
      } else {
        debugPrint(
          '❌ [OBTENER_ENTREGA] Respuesta sin éxito: ${response.message}',
        );
        _errorMessage = response.message;
        notifyListeners();
        return false;
      }
    } catch (e) {
      debugPrint('❌ [OBTENER_ENTREGA] EXCEPCIÓN: $e');
      _errorMessage = 'Error inesperado: ${e.toString()}';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
      debugPrint('❌ [OBTENER_ENTREGA] Retornando false');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Iniciar ruta
  Future<bool> iniciarRuta(
    int entregaId, {
    required double latitud,
    required double longitud,
  }) async {
    _isLoading = true;
    _errorMessage = null;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      notifyListeners();
    });

    try {
      final response = await _entregaService.iniciarRuta(
        entregaId,
        latitud: latitud,
        longitud: longitud,
      );

      if (response.success && response.data != null) {
        _entregaActual = response.data;
        _actualizarEnListaEntregas(_entregaActual!);
        _errorMessage = null;

        // Mostrar notificación de cambio de estado
        await _notificationService.showDeliveryStateChangeNotification(
          deliveryId: _entregaActual!.id,
          newState: _entregaActual!.estado,
          clientName: _entregaActual!.cliente ?? 'Cliente',
        );

        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
        return true;
      } else {
        _errorMessage = response.message;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
        return false;
      }
    } catch (e) {
      _errorMessage = 'Error inesperado: ${e.toString()}';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Marcar llegada
  Future<bool> marcarLlegada(
    int entregaId, {
    required double latitud,
    required double longitud,
  }) async {
    _isLoading = true;
    _errorMessage = null;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      notifyListeners();
    });

    try {
      final response = await _entregaService.marcarLlegada(
        entregaId,
        latitud: latitud,
        longitud: longitud,
      );

      if (response.success && response.data != null) {
        _entregaActual = response.data;
        _actualizarEnListaEntregas(_entregaActual!);
        _errorMessage = null;

        // Mostrar notificación de cambio de estado
        await _notificationService.showDeliveryStateChangeNotification(
          deliveryId: _entregaActual!.id,
          newState: _entregaActual!.estado,
          clientName: _entregaActual!.cliente ?? 'Cliente',
        );

        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
        return true;
      } else {
        _errorMessage = response.message;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
        return false;
      }
    } catch (e) {
      _errorMessage = 'Error inesperado: ${e.toString()}';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
      return false;
    } finally {
      _isLoading = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
    }
  }

  // Confirmar entrega (completa o una venta específica)
  Future<bool> confirmarEntrega(
    int entregaId, {
    int? ventaId, // Si viene, confirma una venta específica
    String? firmaBase64,
    List<String>? fotosBase64,
    String? observaciones,
    // ✅ Estado de venta (ENTREGADA o CANCELADA)
    String? estadoVenta,
    // ✅ FASE 1: Confirmación de Pago
    String? estadoPago,
    double? montoRecibido,
    int? tipoPagoId,
    String? motivoNoPago,
    // ✅ FASE 2: Foto de comprobante
    String? fotoComprobanteBase64,
  }) async {
    _isLoading = true;
    _errorMessage = null;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      notifyListeners();
    });

    try {
      final response = await _entregaService.confirmarEntrega(
        entregaId,
        ventaId: ventaId,
        firmaBase64: firmaBase64,
        fotosBase64: fotosBase64,
        observaciones: observaciones,
        // ✅ Estado de venta
        estadoVenta: estadoVenta,
        // ✅ FASE 1: Pago
        estadoPago: estadoPago,
        montoRecibido: montoRecibido,
        tipoPagoId: tipoPagoId,
        motivoNoPago: motivoNoPago,
        // ✅ FASE 2: Foto de comprobante
        fotoComprobanteBase64: fotoComprobanteBase64,
      );

      // debugPrint("Response: $response");

      if (response.success && response.data != null) {
        _entregaActual = response.data;
        _actualizarEnListaEntregas(_entregaActual!);
        _errorMessage = null;

        // Mostrar notificación de cambio de estado
        await _notificationService.showDeliveryStateChangeNotification(
          deliveryId: _entregaActual!.id,
          newState: _entregaActual!.estado,
          clientName: _entregaActual!.cliente ?? 'Cliente',
        );

        // Si todas las entregas están completadas, mostrar notificación de finalización
        if (_entregas.every(
          (e) => e.estado == 'ENTREGADO' || e.estado == 'CANCELADA',
        )) {
          await _notificationService.showCompletionNotification();
        }

        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
        return true;
      } else {
        _errorMessage = response.message;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
        return false;
      }
    } catch (e) {
      _errorMessage = 'Error inesperado: ${e.toString()}';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
      return false;
    } finally {
      _isLoading = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
    }
  }

  // Reportar novedad
  Future<bool> reportarNovedad(
    int entregaId, {
    required String motivo,
    String? descripcion,
    String? fotoBase64,
  }) async {
    _isLoading = true;
    _errorMessage = null;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      notifyListeners();
    });

    try {
      final response = await _entregaService.reportarNovedad(
        entregaId,
        motivo: motivo,
        descripcion: descripcion,
        fotoBase64: fotoBase64,
      );

      if (response.success && response.data != null) {
        _entregaActual = response.data;
        _actualizarEnListaEntregas(_entregaActual!);
        _errorMessage = null;

        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
        return true;
      } else {
        _errorMessage = response.message;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
        return false;
      }
    } catch (e) {
      _errorMessage = 'Error inesperado: ${e.toString()}';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
      return false;
    } finally {
      _isLoading = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
    }
  }

  // Calcular ETA
  Future<bool> calcularETA(
    int entregaId, {
    required double latDestino,
    required double lngDestino,
  }) async {
    try {
      final response = await _entregaService.calcularETA(
        entregaId,
        latDestino: latDestino,
        lngDestino: lngDestino,
      );

      if (response.success && response.data != null) {
        notifyListeners();
        return true;
      } else {
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  // Obtener historial de estados
  Future<bool> obtenerHistorialEstados(int entregaId) async {
    try {
      final response = await _entregaService.obtenerHistorialEstados(entregaId);

      if (response.success && response.data != null) {
        _historialEstados = response.data!;
        notifyListeners();
        return true;
      } else {
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  // Actualizar entrega en la lista
  void _actualizarEnListaEntregas(Entrega entrega) {
    final index = _entregas.indexWhere((e) => e.id == entrega.id);
    if (index >= 0) {
      _entregas[index] = entrega;
    }
  }

  /// Iniciar escucha de eventos WebSocket
  void iniciarEscuchaWebSocket() {
    debugPrint('🔌 EntregaProvider: Iniciando escucha WebSocket');

    // Escuchar eventos de entregas
    _entregaSubscription = _webSocketService.entregaStream.listen((event) {
      debugPrint('📦 EntregaProvider recibió evento: ${event['type']}');
      _handleEntregaEvent(event);
    });

    // Escuchar eventos de carga/confirmación
    _cargoSubscription = _webSocketService.cargoStream.listen((event) {
      debugPrint(
        '📦 EntregaProvider recibió evento de carga: ${event['type']}',
      );
      _handleCargoEvent(event);
    });

    // ✅ NUEVO: Escuchar eventos de cambio de estado de ventas
    // Cuando entrega → EN_TRANSITO, todas las ventas sincronizadas también lo harán
    _ventaSubscription = _webSocketService.ventaStream.listen((event) {
      debugPrint(
        '📊 EntregaProvider recibió evento de venta: ${event['type']}',
      );
      _handleVentaEvent(event);
    });
  }

  /// Detener escucha de eventos WebSocket
  void detenerEscuchaWebSocket() {
    debugPrint('🔌 EntregaProvider: Deteniendo escucha WebSocket');
    _entregaSubscription?.cancel();
    _cargoSubscription?.cancel();
    _ventaSubscription?.cancel(); // ✅ NUEVO: Cancelar escucha de ventas
  }

  /// Manejar eventos de entregas
  void _handleEntregaEvent(Map<String, dynamic> event) {
    final type = event['type'] as String?;
    final data = event['data'] as Map<String, dynamic>?;

    if (data == null) return;

    switch (type) {
      case 'asignada':
        // ✅ NUEVO: Cuando entrega consolidada se asigna al chofer
        debugPrint('🚚 ENTREGA CONSOLIDADA ASIGNADA');
        debugPrint('   Entrega: #${data['numero_entrega'] ?? 'N/A'}');
        debugPrint('   Chofer: ${data['chofer']?['nombre'] ?? 'N/A'}');
        debugPrint('   Vehículo: ${data['vehiculo']?['placa'] ?? 'N/A'}');
        debugPrint('   Peso Total: ${data['peso_kg']} kg');
        debugPrint(
          '   Cantidad de Ventas: ${data['cantidad_ventas'] ?? 'N/A'}',
        );

        // Mostrar notificación local al chofer
        final numeroEntrega = data['numero_entrega'] as String? ?? 'N/A';
        final nombreChofer =
            data['chofer']?['nombre'] as String? ?? 'Entrega asignada';
        final placaVehiculo = data['vehiculo']?['placa'] as String? ?? 'N/A';
        _notificationService.showEnvioProgramadoNotification(
          envioId: numeroEntrega.hashCode,
          cliente: 'Entrega $numeroEntrega - $placaVehiculo',
          fecha: nombreChofer,
        );

        // Actualizar entrega actual
        _actualizarEntregaActual(data);

        // Notificar listeners para que UI se actualice
        notifyListeners();
        break;

      case 'preparacion_carga':
        debugPrint('📋 Entrega en preparación de carga: ${data['numero']}');
        _actualizarEntregaActual(data);
        break;
      case 'en_carga':
        debugPrint('📦 Entrega en carga: ${data['numero']}');
        _actualizarEntregaActual(data);
        break;
      case 'listo_para_entrega':
        debugPrint('✅ Entrega lista para entrega: ${data['numero']}');
        _actualizarEntregaActual(data);
        break;
      case 'en_transito':
        debugPrint('🚚 Entrega en tránsito: ${data['numero']}');
        _actualizarEntregaActual(data);
        break;
      case 'completada':
        debugPrint('🎉 Entrega completada: ${data['numero']}');
        _actualizarEntregaActual(data);
        break;
      case 'novedad':
        debugPrint('⚠️ Novedad en entrega: ${data['numero']}');
        _actualizarEntregaActual(data);
        break;
      default:
        debugPrint('❓ Evento de entrega desconocido: $type');
    }
  }

  /// Manejar eventos de carga/confirmación
  void _handleCargoEvent(Map<String, dynamic> event) {
    final type = event['type'] as String?;
    final data = event['data'] as Map<String, dynamic>?;

    if (data == null) return;

    switch (type) {
      case 'venta_cargada':
        debugPrint('✔️ Venta cargada: ${data['venta_numero']}');
        // Actualizar entrega actual si existe
        if (_entregaActual?.id == data['entrega_id']) {
          // Podrías recargar la entrega aquí si es necesario
          notifyListeners();
        }
        break;
      case 'progreso':
        debugPrint('📊 Progreso: ${data['confirmadas']}/${data['total']}');
        if (_entregaActual?.id == data['entrega_id']) {
          notifyListeners();
        }
        break;
      case 'confirmado':
        debugPrint('🎉 Carga confirmada: ${data['entrega_numero']}');
        _actualizarEntregaActual(data);
        break;
      default:
        debugPrint('❓ Evento de carga desconocido: $type');
    }
  }

  /// ✅ NUEVO: Manejar eventos de cambio de estado de ventas
  /// Se dispara cuando una venta cambia de estado (ej: EN_TRANSITO)
  /// Esto ocurre cuando su entrega cambió al mismo estado
  void _handleVentaEvent(Map<String, dynamic> event) {
    final type = event['type'] as String?;
    final data = event['data'] as Map<String, dynamic>?;

    if (data == null) return;

    switch (type) {
      case 'estado_cambio':
        debugPrint(
          '📊 Venta #${data['venta_numero']} cambió a: ${data['estado_nuevo']?['codigo']}',
        );
        // Si esta venta pertenece a la entrega actual, actualizar
        if (_entregaActual != null && _entregaActual!.ventas != null) {
          final ventaIndex = _entregaActual!.ventas!.indexWhere(
            (v) => v.id == data['venta_id'],
          );
          if (ventaIndex != -1) {
            // Actualizar estado de la venta específica
            debugPrint('✅ Sincronizado estado de venta en entrega actual');
            notifyListeners(); // Notificar UI que actualice
          }
        }
        break;

      case 'en_transito':
        debugPrint('🚚 Venta #${data['venta_numero']} está EN TRANSITO');
        // Caso especial: venta comenzó a ser entregada
        // Si pertenece a la entrega actual, notificar UI
        if (_entregaActual != null && _entregaActual!.ventas != null) {
          final ventaIndex = _entregaActual!.ventas!.indexWhere(
            (v) => v.id == data['venta_id'],
          );
          if (ventaIndex != -1) {
            debugPrint('✅ Venta en entrega actual está en tránsito');
            notifyListeners();
          }
        }
        break;

      case 'entregada':
        debugPrint('✅ Venta #${data['venta_numero']} fue ENTREGADA');
        // Venta completamente entregada
        if (_entregaActual != null && _entregaActual!.ventas != null) {
          final ventaIndex = _entregaActual!.ventas!.indexWhere(
            (v) => v.id == data['venta_id'],
          );
          if (ventaIndex != -1) {
            debugPrint('✅ Venta en entrega actual fue entregada');
            notifyListeners();
          }
        }
        break;

      case 'problema':
        debugPrint(
          '❌ Problema en venta #${data['venta_numero']}: ${data['motivo']}',
        );
        // Venta con problema (rechazo, novedad, etc)
        if (_entregaActual != null && _entregaActual!.ventas != null) {
          final ventaIndex = _entregaActual!.ventas!.indexWhere(
            (v) => v.id == data['venta_id'],
          );
          if (ventaIndex != -1) {
            debugPrint('⚠️ Problema reportado en venta de entrega actual');
            notifyListeners();
          }
        }
        break;

      case 'preparacion_carga':
        // ✅ NUEVO: Cuando venta entra en PREPARACION_CARGA
        debugPrint('📦 VENTA EN PREPARACION DE CARGA');
        debugPrint(
          '   Cantidad de Ventas: ${data['cantidad_ventas'] ?? 'N/A'}',
        );
        debugPrint('   Ventas: ${data['ventas_numeros']?.join(", ") ?? 'N/A'}');
        debugPrint('   Entrega: #${data['numero_entrega'] ?? 'N/A'}');
        debugPrint('   Mensaje: ${data['mensaje'] ?? 'N/A'}');

        // Mostrar notificación local al usuario
        final cantidadVentas = data['cantidad_ventas'] as int? ?? 1;
        final numeroEntrega = data['numero_entrega'] as String? ?? 'N/A';
        _notificationService.showEnvioProgramadoNotification(
          envioId: numeroEntrega.hashCode,
          cliente:
              'Tu venta${cantidadVentas > 1 ? 's' : ''} (${cantidadVentas}) está en preparación',
          fecha: numeroEntrega,
        );

        // Notificar a listeners para que UI se actualice
        notifyListeners();
        break;

      case 'listo_para_entrega':
        // ✅ NUEVO: Cuando venta cambia a PENDIENTE_ENVIO (listo para entrega)
        debugPrint('✅ VENTA LISTA PARA ENTREGA');
        debugPrint(
          '   Cantidad de Ventas: ${data['cantidad_ventas'] ?? 'N/A'}',
        );
        debugPrint('   Ventas: ${data['ventas_numeros']?.join(", ") ?? 'N/A'}');
        debugPrint('   Entrega: #${data['numero_entrega'] ?? 'N/A'}');
        debugPrint(
          '   Estado Anterior: ${data['estado_logistico_anterior'] ?? 'N/A'}',
        );
        debugPrint(
          '   Estado Nuevo: ${data['estado_logistico_nuevo'] ?? 'N/A'}',
        );
        debugPrint('   Mensaje: ${data['mensaje'] ?? 'N/A'}');

        // Mostrar notificación local al usuario
        final cantidadVentasListo = data['cantidad_ventas'] as int? ?? 1;
        final numeroEntregaListo = data['numero_entrega'] as String? ?? 'N/A';
        _notificationService.showEnvioProgramadoNotification(
          envioId: numeroEntregaListo.hashCode + 1,
          cliente:
              'Tu venta${cantidadVentasListo > 1 ? 's' : ''} (${cantidadVentasListo}) está lista para envío',
          fecha: numeroEntregaListo,
        );

        // Notificar a listeners para que UI se actualice
        notifyListeners();
        break;

      default:
        debugPrint('❓ Evento de venta desconocido: $type');
    }
  }

  /// Actualizar entrega actual desde datos WebSocket
  /// FASE 5/6: Sincroniza automáticamente datos SLA
  void _actualizarEntregaActual(Map<String, dynamic> data) {
    try {
      final entregaActualizada = Entrega.fromJson(data);
      if (_entregaActual?.id == entregaActualizada.id) {
        // Log SLA synchronization if present
        if (entregaActualizada.fechaEntregaComprometida != null) {
          debugPrint(
            '⏰ [SLA SYNC] Entrega ${entregaActualizada.id}:'
            ' Fecha comprometida: ${entregaActualizada.fechaEntregaComprometida}',
          );
          if (entregaActualizada.ventanaEntregaIni != null &&
              entregaActualizada.ventanaEntregaFin != null) {
            debugPrint(
              '⏰ [SLA SYNC] Ventana: '
              '${entregaActualizada.ventanaEntregaIni!.hour}:${entregaActualizada.ventanaEntregaIni!.minute} - '
              '${entregaActualizada.ventanaEntregaFin!.hour}:${entregaActualizada.ventanaEntregaFin!.minute}',
            );
          }
        }

        _entregaActual = entregaActualizada;
        _actualizarEnListaEntregas(entregaActualizada);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('❌ Error actualizando entrega desde WebSocket: $e');
    }
  }

  // Confirmar venta cargada (FASE 2)
  Future<bool> confirmarVentaCargada(
    int entregaId,
    int ventaId, {
    String? notas,
  }) async {
    _isLoading = true;
    _errorMessage = null;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      notifyListeners();
    });

    try {
      final response = await _entregaService.confirmarVentaCargada(
        entregaId,
        ventaId,
        notas: notas,
      );

      if (response.success) {
        // Actualizar la entrega si se devuelve (puede ser null si solo hubo confirmación)
        if (response.data != null) {
          _entregaActual = response.data;
          _actualizarEnListaEntregas(_entregaActual!);
        }
        // Si no hay datos, recargar la entrega para obtener los cambios
        else {
          await obtenerEntrega(entregaId);
        }
        _errorMessage = null;

        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
        return true;
      } else {
        _errorMessage = response.message;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
        return false;
      }
    } catch (e) {
      _errorMessage = 'Error al confirmar venta: ${e.toString()}';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
      return false;
    } finally {
      _isLoading = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
    }
  }

  // Desmarcar venta cargada (FASE 2)
  Future<bool> desmarcarVentaCargada(int entregaId, int ventaId) async {
    _isLoading = true;
    _errorMessage = null;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      notifyListeners();
    });

    try {
      final response = await _entregaService.desmarcarVentaCargada(
        entregaId,
        ventaId,
      );

      if (response.success && response.data != null) {
        _entregaActual = response.data;
        _actualizarEnListaEntregas(_entregaActual!);
        _errorMessage = null;

        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
        return true;
      } else {
        _errorMessage = response.message;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
        return false;
      }
    } catch (e) {
      _errorMessage = 'Error al desmarcar venta: ${e.toString()}';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
      return false;
    } finally {
      _isLoading = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
    }
  }

  // Confirmar cargo completo (FASE 2)
  Future<bool> confirmarCargoCompleto(int entregaId) async {
    debugPrint('🔹 [PROVIDER] confirmarCargoCompleto iniciado');
    _isLoading = true;
    _errorMessage = null;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      notifyListeners();
    });

    try {
      debugPrint('🔹 [PROVIDER] Llamando servicio...');
      final response = await _entregaService.confirmarCargoCompleto(entregaId);
      debugPrint(
        '🔹 [PROVIDER] Respuesta recibida - success: ${response.success}, message: ${response.message}',
      );

      if (response.success && response.data != null) {
        debugPrint('🟢 [PROVIDER] Éxito - confirmando carga');
        _entregaActual = response.data;
        _actualizarEnListaEntregas(_entregaActual!);
        _errorMessage = null;

        // Mostrar notificación de cambio de estado
        await _notificationService.showDeliveryStateChangeNotification(
          deliveryId: _entregaActual!.id,
          newState: _entregaActual!.estado,
          clientName: _entregaActual!.cliente ?? 'Cliente',
        );

        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
        return true;
      } else {
        debugPrint(
          '🔴 [PROVIDER] Error - asignando mensaje: ${response.message}',
        );
        _errorMessage = response.message;
        debugPrint('🔴 [PROVIDER] _errorMessage ahora es: $_errorMessage');
        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
        return false;
      }
    } catch (e) {
      _errorMessage = 'Error al confirmar cargo: ${e.toString()}';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
      return false;
    } finally {
      _isLoading = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
    }
  }

  /// Registra cómo fue la visita a una venta o, con [visitaId], la corrige.
  Future<ApiResponse<void>> guardarVisita({
    required int entregaId,
    required int ventaId,
    int? visitaId,
    required Map<String, dynamic> datos,
  }) => _entregaService.guardarVisita(
    entregaId: entregaId,
    ventaId: ventaId,
    visitaId: visitaId,
    datos: datos,
  );

  /// Elimina lo registrado en una visita.
  Future<ApiResponse<void>> eliminarVisita({
    required int ventaId,
    required int visitaId,
  }) => _entregaService.eliminarVisita(ventaId: ventaId, visitaId: visitaId);

  // Finalizar entrega (FASE 3: Entrega Completada)
  Future<bool> finalizarEntrega(
    int entregaId, {
    required Function(String) onSuccess,
    required Function(String) onError,
    String? firmaBase64,
    List<String>? fotosBase64,
    String? observaciones,
    double? montoRecolectado,
  }) async {
    _isLoading = true;
    _errorMessage = null;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      notifyListeners();
    });

    try {
      debugPrint('✅ Finalizando entrega #$entregaId');

      final response = await _entregaService.finalizarEntrega(
        entregaId,
        firmaBase64: firmaBase64,
        fotosBase64: fotosBase64,
        observaciones: observaciones,
        montoRecolectado: montoRecolectado,
      );

      if (response.success && response.data != null) {
        _entregaActual = response.data;
        _actualizarEnListaEntregas(_entregaActual!);
        _errorMessage = null;

        // Mostrar notificación de cambio de estado
        await _notificationService.showDeliveryStateChangeNotification(
          deliveryId: _entregaActual!.id,
          newState: _entregaActual!.estado,
          clientName: _entregaActual!.cliente ?? 'Cliente',
        );

        // Llamar callback de éxito
        onSuccess(response.message ?? 'Entrega finalizada correctamente');

        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
        return true;
      } else {
        _errorMessage = response.message;

        // Llamar callback de error
        onError(_errorMessage ?? 'Error desconocido');

        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
        return false;
      }
    } catch (e) {
      _errorMessage = 'Error inesperado: ${e.toString()}';
      onError(_errorMessage!);

      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
      return false;
    } finally {
      _isLoading = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
    }
  }

  // Obtener progreso de entrega (FASE 2)
  Future<Map<String, dynamic>?> obtenerProgresoEntrega(int entregaId) async {
    try {
      final response = await _entregaService.obtenerProgresoEntrega(entregaId);

      if (response.success && response.data != null) {
        return response.data!;
      } else {
        _errorMessage = response.message;
        return null;
      }
    } catch (e) {
      _errorMessage = 'Error al obtener progreso: ${e.toString()}';
      return null;
    }
  }

  /// Marcar carga como entregada (cambiar estado a ENTREGADO)
  /// Se usa cuando el estado está EN_TRANSITO y el chofer ha entregado la carga
  Future<bool> marcarCargaEntregada(int entregaId) async {
    _isLoading = true;
    _errorMessage = null;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      notifyListeners();
    });

    try {
      // Validar que la entrega esté cargada
      if (_entregaActual == null) {
        _errorMessage = 'Entrega no cargada';
        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
        return false;
      }

      final estadoActual =
          _entregaActual!.estadoEntregaCodigo ?? _entregaActual!.estado;
      debugPrint('🔍 [MARCAR_ENTREGADA] Estado actual: $estadoActual');

      // Validar que esté en estado LLEGO
      if (estadoActual != 'LLEGO') {
        _errorMessage =
            'La entrega debe estar en estado LLEGO. Estado actual: $estadoActual';
        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
        return false;
      }

      debugPrint(
        '✅ [MARCAR_ENTREGADA] Validación OK, marcando como entregada...',
      );

      // Cambiar estado a ENTREGADO
      final respuestaEstado = await _entregaService.actualizarEstado(
        entregaId,
        estado: 'ENTREGADO',
      );

      if (!respuestaEstado.success) {
        _errorMessage =
            'Error marcando como entregada: ${respuestaEstado.message}';
        WidgetsBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
        return false;
      }

      // Actualizar la entrega actual con la respuesta
      _entregaActual = respuestaEstado.data;
      _actualizarEnListaEntregas(_entregaActual!);

      debugPrint('✅ [MARCAR_ENTREGADA] Carga marcada como entregada');

      // Mostrar notificación de cambio de estado
      await _notificationService.showDeliveryStateChangeNotification(
        deliveryId: _entregaActual!.id,
        newState: _entregaActual!.estado,
        clientName: _entregaActual!.cliente ?? 'Cliente',
      );

      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });

      return true;
    } catch (e) {
      _errorMessage = 'Error inesperado: ${e.toString()}';
      debugPrint('❌ [MARCAR_ENTREGADA] Excepción: $e');
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
      return false;
    }
  }

  // Limpiar
  void limpiar() {
    _entregas = [];
    _estadisticas = null;
    _entregaActual = null;
    _historialEstados = [];
    _isLoading = false;
    _errorMessage = null;
    detenerEscuchaWebSocket();
    notifyListeners();
  }

  // ✅ FASE 2: Obtener tipos de pago desde la API (sin hardcoding)
  Future<ApiResponse<List>> obtenerTiposPago() async {
    try {
      final response = await _entregaService.obtenerTiposPago();
      return response;
    } catch (e) {
      debugPrint('Error en obtenerTiposPago provider: $e');
      return ApiResponse<List>(
        success: false,
        message: 'Error al obtener tipos de pago: ${e.toString()}',
      );
    }
  }

  // ✅ NUEVO: Obtener localidades únicas de todas las entregas
  List<Map<String, dynamic>> obtenerLocalidadesUnicas() {
    final localidadesMap = <int, Map<String, dynamic>>{};

    for (var entrega in _entregas) {
      for (var venta in entrega.ventas) {
        if (venta.direccionCliente != null) {
          final locId = venta.direccionCliente?.localidad?.id;
          if (!localidadesMap.containsKey(locId)) {
            localidadesMap[locId!] = {
              'id': locId,
              'nombre': venta.direccionCliente?.localidad!.nombre,
              'codigo': venta.direccionCliente?.localidad!.codigo,
            };
          }
        }
      }
    }

    // Retornar lista ordenada por nombre
    final localidades = localidadesMap.values.toList();
    localidades.sort(
      (a, b) => (a['nombre'] as String).compareTo(b['nombre'] as String),
    );

    debugPrint(
      '🏘️ [ENTREGA_PROVIDER] Localidades únicas encontradas: ${localidades.length}',
    );
    return localidades;
  }

  /// Las ventas de una entrega, con sus productos y lo cobrado.
  Future<ApiResponse<VentasEntrega>> obtenerVentasResumidas(int entregaId) =>
      _entregaService.obtenerVentasResumidas(entregaId);

  /// Los productos de toda la entrega, sumados.
  Future<ApiResponse<ProductosAgrupados>> obtenerProductosAgrupados(
    int entregaId,
  ) => _entregaService.obtenerProductosAgrupados(entregaId);
}
