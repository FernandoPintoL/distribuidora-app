import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../config/websocket_config.dart';

class WebSocketService {
  static final WebSocketService _instance = WebSocketService._internal();
  factory WebSocketService() => _instance;
  WebSocketService._internal();

  io.Socket? _socket;
  bool _isConnected = false;
  int _reconnectionAttempts = 0;

  // Credenciales de la última conexión: se reutilizan para volver a
  // autenticarse cuando el socket se reconecta (p. ej. si el servidor se reinicia).
  // Sin re-autenticar, el servidor no vuelve a unir al usuario a su sala user_X
  // y las notificaciones personales (entrega asignada, etc.) se pierden.
  String? _lastToken;
  int? _lastUserId;
  String? _lastUserType;
  bool _isConnecting = false;

  // Callbacks para eventos
  final Map<String, Function(dynamic)> _eventHandlers = {};

  // Stream controllers para notificaciones
  final _proformaController = StreamController<Map<String, dynamic>>.broadcast();
  final _coordinacionController = StreamController<Map<String, dynamic>>.broadcast(); // NUEVO
  final _stockController = StreamController<Map<String, dynamic>>.broadcast();
  final _envioController = StreamController<Map<String, dynamic>>.broadcast();
  final _ubicacionController = StreamController<Map<String, dynamic>>.broadcast();
  final _rutaController = StreamController<Map<String, dynamic>>.broadcast();
  final _entregaController = StreamController<Map<String, dynamic>>.broadcast(); // NUEVO para entregas
  final _cargoController = StreamController<Map<String, dynamic>>.broadcast(); // NUEVO para cargas
  final _ventaController = StreamController<Map<String, dynamic>>.broadcast(); // ✅ NUEVO para ventas
  final _creditoController = StreamController<Map<String, dynamic>>.broadcast(); // ✅ NUEVO para créditos FASE 3
  final _notificacionRecurrenteController = StreamController<Map<String, dynamic>>.broadcast(); // ✅ NUEVO para notificaciones recurrentes FASE 3
  final _prestamoController = StreamController<Map<String, dynamic>>.broadcast(); // ✅ NUEVO para préstamos
  final _devolucionController = StreamController<Map<String, dynamic>>.broadcast(); // ✅ NUEVO para devoluciones
  final _stockDisponibleController = StreamController<Map<String, dynamic>>.broadcast(); // ✅ NUEVO para stock disponible
  final _connectionController = StreamController<bool>.broadcast();

  // Getters de streams
  Stream<Map<String, dynamic>> get proformaStream => _proformaController.stream;
  Stream<Map<String, dynamic>> get coordinacionStream => _coordinacionController.stream; // NUEVO
  Stream<Map<String, dynamic>> get stockStream => _stockController.stream;
  Stream<Map<String, dynamic>> get envioStream => _envioController.stream;
  Stream<Map<String, dynamic>> get ubicacionStream => _ubicacionController.stream;
  Stream<Map<String, dynamic>> get rutaStream => _rutaController.stream;
  Stream<Map<String, dynamic>> get entregaStream => _entregaController.stream; // NUEVO para entregas
  Stream<Map<String, dynamic>> get cargoStream => _cargoController.stream; // NUEVO para cargas
  Stream<Map<String, dynamic>> get ventaStream => _ventaController.stream; // ✅ NUEVO para ventas
  Stream<Map<String, dynamic>> get creditoStream => _creditoController.stream; // ✅ NUEVO para créditos FASE 3
  Stream<Map<String, dynamic>> get notificacionRecurrenteStream => _notificacionRecurrenteController.stream; // ✅ NUEVO para notificaciones recurrentes FASE 3
  Stream<Map<String, dynamic>> get prestamoStream => _prestamoController.stream; // ✅ NUEVO para préstamos
  Stream<Map<String, dynamic>> get devolucionStream => _devolucionController.stream; // ✅ NUEVO para devoluciones
  Stream<Map<String, dynamic>> get stockDisponibleStream => _stockDisponibleController.stream; // ✅ NUEVO para stock disponible
  Stream<bool> get connectionStream => _connectionController.stream;

  bool get isConnected => _isConnected;

  /// Conectar al servidor WebSocket
  Future<void> connect({
    required String token,
    required int userId,
    String userType = 'cliente',
  }) async {
    if (_socket != null && _isConnected) {
      debugPrint('⚠️ Ya conectado al WebSocket');
      return;
    }

    _lastToken = token;
    _lastUserId = userId;
    _lastUserType = userType;

    try {
      debugPrint('🔌 Conectando a WebSocket: ${WebSocketConfig.currentUrl}');

      final connectionCompleter = Completer<void>();

      // 🧹 Al reconectar, descartar el socket anterior y sus listeners.
      // Sin esto, cada reconexión (watchdog) volvía a registrar los `.on(...)`
      // sobre la misma instancia cacheada y cada evento llegaba N veces.
      if (_socket != null) {
        _socket!.clearListeners();
        _socket!.dispose();
        _socket = null;
      }

      _socket = io.io(
        WebSocketConfig.currentUrl,
        io.OptionBuilder()
            .setTransports(['websocket']) // Forzar WebSocket (no polling)
            .enableForceNew() // No reutilizar la instancia cacheada por URL
            .disableAutoConnect() // Conectar manualmente
            .setTimeout(WebSocketConfig.connectionTimeout.inMilliseconds)
            .setReconnectionDelay(WebSocketConfig.reconnectionDelay.inMilliseconds)
            .setReconnectionAttempts(WebSocketConfig.maxReconnectionAttempts)
            .setExtraHeaders({
              'Authorization': 'Bearer $token',
            })
            .build(),
      );

      // Listener temporal para la conexión inicial
      _socket!.onConnect((_) {
        debugPrint('🔌 Socket conectado (inicial)');
        if (!connectionCompleter.isCompleted) {
          connectionCompleter.complete();
        }
      });

      _socket!.onConnectError((data) {
        debugPrint('❌ Error de conexión (inicial): $data');
        if (!connectionCompleter.isCompleted) {
          connectionCompleter.completeError(Exception('Error de conexión: $data'));
        }
      });

      // Configurar listeners de conexión
      _setupConnectionListeners();

      // Configurar listeners de eventos
      _setupEventListeners();

      // Conectar
      _socket!.connect();

      // Esperar a que conecte
      await connectionCompleter.future.timeout(
        WebSocketConfig.connectionTimeout,
        onTimeout: () {
          throw TimeoutException('Timeout al conectar a WebSocket');
        },
      );

      // Autenticar
      await _authenticate(
        token: token,
        userId: userId,
        userType: userType,
      );

      debugPrint('✅ Conectado a WebSocket');
    } catch (e) {
      debugPrint('❌ Error conectando a WebSocket: $e');
      _isConnected = false;
      _connectionController.add(false);
      rethrow;
    }
  }

  /// Reconectar con las últimas credenciales si el socket quedó desconectado
  /// (por ejemplo, si se agotaron los intentos automáticos de reconexión).
  Future<void> reconnectIfNeeded() async {
    if (_isConnected || _isConnecting) return;
    if (_lastToken == null || _lastUserId == null) return;
    _isConnecting = true;
    try {
      await connect(
        token: _lastToken!,
        userId: _lastUserId!,
        userType: _lastUserType ?? 'cliente',
      );
    } catch (e) {
      debugPrint('❌ [reconnectIfNeeded] No se pudo reconectar: $e');
    } finally {
      _isConnecting = false;
    }
  }

  /// Autenticar usuario con token Sanctum
  Future<void> _authenticate({
    required String token,
    required int userId,
    required String userType,
  }) async {
    final completer = Completer<void>();

    // Listener temporal para respuesta de autenticación
    _socket!.once(WebSocketConfig.eventAuthenticated, (data) {
      debugPrint('✅ Autenticado en WebSocket: $data');
      debugPrint('   - userId: ${data['userId']}');
      debugPrint('   - userType: ${data['userType']}');
      debugPrint('   - tokenValidated: ${data['tokenValidated'] ?? 'N/A'}');
      debugPrint('   - authMethod: ${data['authMethod'] ?? 'N/A'}');
      _isConnected = true;
      _reconnectionAttempts = 0;
      _connectionController.add(true);

      // ✅ NUEVO: Suscribirse a canales según el rol del usuario
      _subscribeToRoleChannels(userType);

      completer.complete();
    });

    _socket!.once(WebSocketConfig.eventAuthenticationError, (data) {
      debugPrint('❌ Error de autenticación: $data');
      debugPrint('   - Code: ${data['code'] ?? 'UNKNOWN'}');
      debugPrint('   - Message: ${data['message'] ?? 'Sin mensaje'}');
      _isConnected = false;
      _connectionController.add(false);
      completer.completeError(Exception('Error de autenticación: ${data['message']}'));
    });

    // Enviar credenciales con token Sanctum
    // ⭐ IMPORTANTE: El servidor valida el token contra la BD de Laravel
    _socket!.emit(WebSocketConfig.eventAuthenticate, {
      'userId': userId,
      'userType': userType,
      'token': token, // ⭐ Token Sanctum - validado contra PostgreSQL
    });

    debugPrint('📡 Enviando evento authenticate con token Sanctum');

    // Esperar respuesta con timeout
    return completer.future.timeout(
      const Duration(seconds: 5),
      onTimeout: () {
        throw TimeoutException('Timeout esperando autenticación');
      },
    );
  }

  /// Configurar listeners de conexión
  void _setupConnectionListeners() {
    _socket!.onConnect((_) {
      debugPrint('🔌 Socket conectado');
    });

    _socket!.onDisconnect((_) {
      debugPrint('🔌 Socket desconectado');
      _isConnected = false;
      _connectionController.add(false);
    });

    _socket!.onConnectError((data) {
      debugPrint('❌ Error de conexión: $data');
      _isConnected = false;
      _connectionController.add(false);
    });

    _socket!.onError((data) {
      debugPrint('❌ Error en socket: $data');
    });

    _socket!.on(WebSocketConfig.eventServerShutdown, (data) {
      debugPrint('⚠️ Servidor cerrándose: ${data['message']}');
      // Opcional: Mostrar mensaje al usuario
    });

    _socket!.onReconnect((data) {
      debugPrint('🔄 Reconectado (intento ${_reconnectionAttempts + 1})');
      _reconnectionAttempts++;
      // Volver a autenticarse para que el servidor nos una otra vez a user_X
      if (_lastToken != null && _lastUserId != null) {
        _authenticate(
          token: _lastToken!,
          userId: _lastUserId!,
          userType: _lastUserType ?? 'cliente',
        ).catchError((e) {
          debugPrint('❌ Error re-autenticando tras reconexión: $e');
        });
      }
    });

    _socket!.onReconnectError((data) {
      debugPrint('❌ Error reconectando: $data');
    });

    _socket!.onReconnectFailed((_) {
      debugPrint('❌ Falló reconexión después de ${WebSocketConfig.maxReconnectionAttempts} intentos');
      _isConnected = false;
      _connectionController.add(false);
    });
  }

  /// Configurar listeners de eventos de negocio
  void _setupEventListeners() {
    // Eventos de proformas
    _socket!.on(WebSocketConfig.eventProformaCreated, (data) {
      debugPrint('📦 Proforma creada: $data');
      _proformaController.add({
        'type': 'created',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventProformaCreated, data);
    });

    _socket!.on(WebSocketConfig.eventProformaApproved, (data) {
      debugPrint('✅ Proforma aprobada: $data');
      _proformaController.add({
        'type': 'approved',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventProformaApproved, data);
    });

    _socket!.on(WebSocketConfig.eventProformaUpdated, (data) {
      debugPrint('📝 Proforma actualizada: $data');
      _proformaController.add({
        'type': 'updated',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventProformaUpdated, data);
    });

    _socket!.on(WebSocketConfig.eventProformaRejected, (data) {
      debugPrint('❌ Proforma rechazada: $data');
      _proformaController.add({
        'type': 'rejected',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventProformaRejected, data);
    });

    _socket!.on(WebSocketConfig.eventProformaConverted, (data) {
      debugPrint('🔄 Proforma convertida a venta: $data');
      _proformaController.add({
        'type': 'converted',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventProformaConverted, data);
    });

    // Evento de coordinación de entrega (NUEVO)
    _socket!.on(WebSocketConfig.eventProformaCoordinationUpdated, (data) {
      debugPrint('📍 Coordinación de entrega actualizada: $data');
      _coordinacionController.add({
        'type': 'coordination_updated',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventProformaCoordinationUpdated, data);
    });

    // Eventos de Stock
    _socket!.on(WebSocketConfig.eventStockReserved, (data) {
      debugPrint('🔒 Stock reservado: $data');
      _stockController.add({
        'type': 'reserved',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventStockReserved, data);
    });

    _socket!.on(WebSocketConfig.eventStockExpiring, (data) {
      debugPrint('⏰ Reserva expirando: $data');
      _stockController.add({
        'type': 'expiring',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventStockExpiring, data);
    });

    _socket!.on(WebSocketConfig.eventStockUpdated, (data) {
      debugPrint('📦 Stock actualizado: $data');
      _stockController.add({
        'type': 'updated',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventStockUpdated, data);
    });

    // Eventos de Pagos
    _socket!.on(WebSocketConfig.eventPaymentConfirmed, (data) {
      debugPrint('💰 Pago confirmado: $data');
      _handleEvent(WebSocketConfig.eventPaymentConfirmed, data);
    });

    // Eventos de Envíos/Logística
    _socket!.on(WebSocketConfig.eventEnvioProgramado, (data) {
      debugPrint('📅 Envío programado: $data');
      _envioController.add({
        'type': 'programado',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventEnvioProgramado, data);
    });

    _socket!.on(WebSocketConfig.eventEnvioEnPreparacion, (data) {
      debugPrint('📦 Envío en preparación: $data');
      _envioController.add({
        'type': 'en_preparacion',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventEnvioEnPreparacion, data);
    });

    _socket!.on(WebSocketConfig.eventEnvioEnRuta, (data) {
      debugPrint('🚛 Envío en ruta: $data');
      _envioController.add({
        'type': 'en_ruta',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventEnvioEnRuta, data);
    });

    // ✅ NUEVO: Evento chofer llegó
    _socket!.on('chofer.llego', (data) {
      debugPrint('📍 Chofer llegó: $data');
      _envioController.add({
        'type': 'chofer_llego',
        'data': data,
      });
      _handleEvent('chofer.llego', data);
    });

    _socket!.on(WebSocketConfig.eventUbicacionActualizada, (data) {
      debugPrint('📍 Ubicación actualizada: ${data['coordenadas']}');
      _ubicacionController.add({
        'type': 'ubicacion',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventUbicacionActualizada, data);
    });

    _socket!.on(WebSocketConfig.eventEnvioProximo, (data) {
      debugPrint('⏰ Envío próximo: ${data['tiempo_estimado_min']} min');
      _envioController.add({
        'type': 'proximo',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventEnvioProximo, data);
    });

    _socket!.on(WebSocketConfig.eventEnvioEntregado, (data) {
      debugPrint('✅ Envío entregado: $data');
      _envioController.add({
        'type': 'entregado',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventEnvioEntregado, data);
    });

    _socket!.on(WebSocketConfig.eventEntregaRechazada, (data) {
      debugPrint('❌ Entrega rechazada: ${data['motivo']}');
      _envioController.add({
        'type': 'rechazada',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventEntregaRechazada, data);
    });

    // ✅ NUEVO: Evento entrega consolidada creada
    _socket!.on(WebSocketConfig.eventEntregaCreada, (data) {
      debugPrint('🚚 NUEVA ENTREGA CONSOLIDADA CREADA');
      debugPrint('   Entrega ID: ${data['entrega_id']}');
      debugPrint('   Número: ${data['entrega_numero']}');
      debugPrint('   Chofer: ${data['chofer_nombre']}');
      debugPrint('   Vehículo: ${data['vehiculo_placa']}');
      debugPrint('   Cantidad Ventas: ${data['ventas_count']}');
      _entregaController.add({
        'type': 'creada',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventEntregaCreada, data);
    });

    // ✅ NUEVO: Evento cambio de estado de entrega
    _socket!.on(WebSocketConfig.eventEntregaEstadoCambio, (data) {
      debugPrint('📊 ENTREGA CAMBIO DE ESTADO');
      debugPrint('   Entrega ID: ${data['entrega_id']}');
      debugPrint('   Número: ${data['numero_entrega']}');
      debugPrint('   Estado Nuevo: ${data['estado_nuevo']}');
      debugPrint('   Chofer: ${data['chofer']?['nombre']}');
      debugPrint('   Cantidad Ventas: ${data['cantidad_ventas']}');
      debugPrint('   Monto Total: ${data['monto_total']}');
      _entregaController.add({
        'type': 'estado_cambio',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventEntregaEstadoCambio, data);
    });

    // ✅ NUEVO: Evento venta asignada a entrega
    _socket!.on(WebSocketConfig.eventVentaAsignadaEntrega, (data) {
      debugPrint('📦 Venta asignada a entrega: Folio ${data['venta_id']} → Entrega ${data['entrega_id']}');
      _entregaController.add({
        'type': 'venta_asignada',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventVentaAsignadaEntrega, data);
    });

    // ✅ NUEVO: Evento reporte de carga generado
    _socket!.on(WebSocketConfig.eventReporteCargoGenerado, (data) {
      debugPrint('📋 REPORTE DE CARGA GENERADO');
      debugPrint('   Entrega ID: ${data['entrega_id']}');
      debugPrint('   Entrega Número: ${data['entrega_numero']}');
      debugPrint('   Reporte ID: ${data['reporte_id']}');
      debugPrint('   Reporte Número: ${data['reporte_numero']}');
      debugPrint('   Cantidad Ventas: ${data['ventas_count']}');
      _cargoController.add({
        'type': 'reporte_generado',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventReporteCargoGenerado, data);
    });

    // Eventos de Rutas (nuevos)
    _socket!.on(WebSocketConfig.eventRutaPlanificada, (data) {
      debugPrint('📍 Ruta planificada: ${data['codigo']} (${data['cantidad_paradas']} paradas)');
      _rutaController.add({
        'type': 'planificada',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventRutaPlanificada, data);
    });

    _socket!.on(WebSocketConfig.eventRutaModificada, (data) {
      debugPrint('📝 Ruta modificada: ${data['codigo']} - ${data['tipo_cambio']}');
      _rutaController.add({
        'type': 'modificada',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventRutaModificada, data);
    });

    _socket!.on(WebSocketConfig.eventRutaDetalleActualizado, (data) {
      debugPrint('📦 Parada actualizada: ${data['cliente_nombre']} - ${data['estado_actual']}');
      _rutaController.add({
        'type': 'detalle_actualizado',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventRutaDetalleActualizado, data);
    });

    // ✅ NUEVO: Evento de entrega consolidada asignada al chofer
    _socket!.on(WebSocketConfig.eventEntregaAsignada, (data) {
      debugPrint('🚚 ENTREGA CONSOLIDADA ASIGNADA: #${data['numero_entrega']}');
      debugPrint('   Chofer: ${data['chofer']?['nombre'] ?? 'N/A'}');
      debugPrint('   Vehículo: ${data['vehiculo']?['placa'] ?? 'N/A'}');
      debugPrint('   Peso Total: ${data['peso_kg']} kg');
      _entregaController.add({
        'type': 'asignada',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventEntregaAsignada, data);
    });

    // Eventos de Entregas/Cargas (flujo de preparación y carga)
    _socket!.on(WebSocketConfig.eventEntregaProgramada, (data) {
      debugPrint('📅 Entrega programada: #${data['numero']}');
      _entregaController.add({
        'type': 'programada',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventEntregaProgramada, data);
    });

    _socket!.on(WebSocketConfig.eventEntregaEnPreparacionCarga, (data) {
      debugPrint('📋 Entrega en preparación de carga: #${data['numero']}');
      _entregaController.add({
        'type': 'preparacion_carga',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventEntregaEnPreparacionCarga, data);
    });

    _socket!.on(WebSocketConfig.eventEntregaEnCarga, (data) {
      debugPrint('📦 Entrega en carga: #${data['numero']}');
      _entregaController.add({
        'type': 'en_carga',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventEntregaEnCarga, data);
    });

    _socket!.on(WebSocketConfig.eventEntregaListoParaEntrega, (data) {
      debugPrint('✅ Entrega lista para entrega: #${data['numero']}');
      _entregaController.add({
        'type': 'listo_para_entrega',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventEntregaListoParaEntrega, data);
    });

    _socket!.on(WebSocketConfig.eventEntregaEnTransito, (data) {
      debugPrint('🚚 Entrega en tránsito: #${data['numero']}');
      _entregaController.add({
        'type': 'en_transito',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventEntregaEnTransito, data);
    });

    _socket!.on(WebSocketConfig.eventEntregaCompletada, (data) {
      debugPrint('🎉 Entrega completada: #${data['numero']}');
      _entregaController.add({
        'type': 'completada',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventEntregaCompletada, data);
    });

    _socket!.on(WebSocketConfig.eventEntregaNovedad, (data) {
      debugPrint('⚠️ Novedad en entrega: #${data['numero']} - ${data['motivo']}');
      _entregaController.add({
        'type': 'novedad',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventEntregaNovedad, data);
    });

    _socket!.on(WebSocketConfig.eventEntregaCancelada, (data) {
      debugPrint('❌ Entrega cancelada: #${data['numero']}');
      _entregaController.add({
        'type': 'cancelada',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventEntregaCancelada, data);
    });

    // Eventos de Confirmación de Cargas
    _socket!.on(WebSocketConfig.eventVentaCargada, (data) {
      debugPrint('✔️ Venta cargada: #${data['venta_numero']} en entrega #${data['entrega_numero']}');
      _cargoController.add({
        'type': 'venta_cargada',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventVentaCargada, data);
    });

    _socket!.on(WebSocketConfig.eventCargoProgreso, (data) {
      debugPrint('📊 Progreso de carga: ${data['confirmadas']}/${data['total']} (${data['porcentaje']}%)');
      _cargoController.add({
        'type': 'progreso',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventCargoProgreso, data);
    });

    _socket!.on(WebSocketConfig.eventCargoConfirmado, (data) {
      debugPrint('🎉 Carga completamente confirmada: #${data['entrega_numero']}');
      _cargoController.add({
        'type': 'confirmado',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventCargoConfirmado, data);
    });

    // ✅ Eventos de Ventas (Tracking de estado logístico)
    // Cliente recibe notificación de cambios en su venta
    _socket!.on(WebSocketConfig.eventVentaEstadoCambio, (data) {
      debugPrint('📊 Venta estado cambió: #${data['venta_numero']} → ${data['estado_nuevo']['codigo']}');
      _ventaController.add({
        'type': 'estado_cambio',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventVentaEstadoCambio, data);
    });

    _socket!.on(WebSocketConfig.eventVentaEnTransito, (data) {
      debugPrint('🚚 Venta en tránsito: #${data['venta_numero']}');
      _ventaController.add({
        'type': 'en_transito',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventVentaEnTransito, data);
    });

    _socket!.on(WebSocketConfig.eventVentaEntregada, (data) {
      debugPrint('✅ Venta entregada: #${data['venta_numero']}');
      _ventaController.add({
        'type': 'entregada',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventVentaEntregada, data);
    });

    _socket!.on(WebSocketConfig.eventVentaProblema, (data) {
      debugPrint('❌ Problema en venta: #${data['venta_numero']} - ${data['motivo']}');
      _ventaController.add({
        'type': 'problema',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventVentaProblema, data);
    });

    _socket!.on(WebSocketConfig.eventVentaActualizada, (data) {
      _ventaController.add({
        'type': 'actualizada',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventVentaActualizada, data);
    });

    // ✅ NUEVO: Evento cuando venta entra en PREPARACION_CARGA
    _socket!.on(WebSocketConfig.eventVentaPreparacionCarga, (data) {
      debugPrint('📦 VENTA EN PREPARACION DE CARGA');
      debugPrint('   Cantidad de Ventas: ${data['cantidad_ventas'] ?? 'N/A'}');
      debugPrint('   Ventas: ${data['ventas_numeros']?.join(", ") ?? 'N/A'}');
      debugPrint('   Entrega: #${data['numero_entrega'] ?? 'N/A'}');
      debugPrint('   Chofer: ${data['chofer']?['nombre'] ?? 'N/A'}');
      debugPrint('   Vehículo: ${data['vehiculo']?['placa'] ?? 'N/A'}');
      debugPrint('   Mensaje: ${data['mensaje'] ?? 'N/A'}');
      _ventaController.add({
        'type': 'preparacion_carga',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventVentaPreparacionCarga, data);
    });

    // ✅ NUEVO: Evento cuando venta está lista para entrega (cambia a PENDIENTE_ENVIO)
    _socket!.on(WebSocketConfig.eventVentaListoParaEntrega, (data) {
      debugPrint('✅ VENTA LISTA PARA ENTREGA');
      debugPrint('   Cantidad de Ventas: ${data['cantidad_ventas'] ?? 'N/A'}');
      debugPrint('   Ventas: ${data['ventas_numeros']?.join(", ") ?? 'N/A'}');
      debugPrint('   Entrega: #${data['numero_entrega'] ?? 'N/A'}');
      debugPrint('   Estado Anterior: ${data['estado_logistico_anterior'] ?? 'N/A'}');
      debugPrint('   Estado Nuevo: ${data['estado_logistico_nuevo'] ?? 'N/A'}');
      debugPrint('   Chofer: ${data['chofer']?['nombre'] ?? 'N/A'}');
      debugPrint('   Vehículo: ${data['vehiculo']?['placa'] ?? 'N/A'}');
      debugPrint('   Mensaje: ${data['mensaje'] ?? 'N/A'}');
      _ventaController.add({
        'type': 'listo_para_entrega',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventVentaListoParaEntrega, data);
    });

    // ✅ NUEVO: Evento venta confirmada como entregada (para admin/manager)
    _socket!.on(WebSocketConfig.eventVentaConfirmadaEntrega, (data) {
      debugPrint('✅ VENTA CONFIRMADA COMO ENTREGADA (Admin/Manager)');
      debugPrint('   Venta: #${data['venta_numero']}');
      debugPrint('   Entrega: #${data['entrega_numero']}');
      debugPrint('   Cliente: ${data['cliente_nombre']}');
      debugPrint('   Tipo Confirmación: ${data['tipo_confirmacion']}');
      debugPrint('   Chofer: ${data['chofer_nombre']}');
      debugPrint('   Total: Bs. ${data['total']}');
      _ventaController.add({
        'type': 'confirmada_entrega',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventVentaConfirmadaEntrega, data);
    });

    // ✅ NUEVO: Evento cliente venta confirmada como entregada (para cliente)
    _socket!.on(WebSocketConfig.eventClienteVentaConfirmada, (data) {
      debugPrint('✅ TU VENTA FUE CONFIRMADA');
      debugPrint('   Venta: #${data['venta_numero']}');
      debugPrint('   Entrega: #${data['entrega_numero']}');
      debugPrint('   Tipo Confirmación: ${data['tipo_confirmacion']}');
      debugPrint('   Chofer: ${data['chofer_nombre']}');
      _ventaController.add({
        'type': 'cliente_venta_confirmada',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventClienteVentaConfirmada, data);
    });

    // ✅ NUEVO: Evento preventista venta confirmada como entregada (para preventista)
    _socket!.on(WebSocketConfig.eventPreventistaVentaConfirmada, (data) {
      debugPrint('✅ TU VENTA FUE CONFIRMADA (PREVENTISTA)');
      debugPrint('   Venta: #${data['venta_numero']}');
      debugPrint('   Entrega: #${data['entrega_numero']}');
      debugPrint('   Cliente: ${data['cliente_nombre']}');
      debugPrint('   Tipo Confirmación: ${data['tipo_confirmacion']}');
      debugPrint('   Chofer: ${data['chofer_nombre']}');
      _ventaController.add({
        'type': 'preventista_venta_confirmada',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventPreventistaVentaConfirmada, data);
    });

    // ✅ NUEVO: Evento cuando entrega salió a entrega (para cliente)
    _socket!.on(WebSocketConfig.eventEntregaSalidoAEntrega, (data) {
      debugPrint('🚚 TU PEDIDO SALIÓ A ENTREGA (CLIENTE)');
      debugPrint('   Venta: #${data['venta_numero']}');
      debugPrint('   Entrega: #${data['entrega_numero']}');
      debugPrint('   Chofer: ${data['chofer_nombre']}');
      debugPrint('   Vehículo: ${data['vehiculo_placa']}');
      _ventaController.add({
        'type': 'entrega_salido_cliente',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventEntregaSalidoAEntrega, data);
    });

    // ✅ NUEVO: Evento cuando entrega salió a entrega (para preventista)
    _socket!.on(WebSocketConfig.eventEntregaSalidoPreventistaEntrega, (data) {
      debugPrint('🚚 VENTA SALIÓ A ENTREGA (PREVENTISTA)');
      debugPrint('   Venta: #${data['venta_numero']}');
      debugPrint('   Entrega: #${data['entrega_numero']}');
      debugPrint('   Cliente: ${data['cliente_nombre']}');
      debugPrint('   Chofer: ${data['chofer_nombre']}');
      _ventaController.add({
        'type': 'entrega_salido_preventista',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventEntregaSalidoPreventistaEntrega, data);
    });

    // ✅ NUEVA FASE 3: Eventos de Créditos
    // Notificación de crédito vencido
    _socket!.on(WebSocketConfig.eventCreditoVencido, (data) {
      debugPrint('⚠️ CRÉDITO VENCIDO: Cliente #${data['cliente_id']} - ${data['cliente_nombre']}');
      debugPrint('   Saldo Pendiente: Bs. ${data['saldo_pendiente']}');
      debugPrint('   Días Vencido: ${data['dias_vencido']}');
      _creditoController.add({
        'type': 'vencido',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventCreditoVencido, data);
    });

    // Notificación de crédito crítico (>80% utilización)
    _socket!.on(WebSocketConfig.eventCreditoCritico, (data) {
      debugPrint('🔴 CRÉDITO CRÍTICO: Cliente #${data['cliente_id']} - ${data['cliente_nombre']}');
      debugPrint('   Porcentaje Utilizado: ${data['porcentaje_utilizado']}%');
      debugPrint('   Saldo Disponible: Bs. ${data['saldo_disponible']}');
      _creditoController.add({
        'type': 'critico',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventCreditoCritico, data);
    });

    // Notificación de pago registrado en crédito
    _socket!.on(WebSocketConfig.eventCreditoPagoRegistrado, (data) {
      debugPrint('✅ PAGO DE CRÉDITO REGISTRADO: Cliente #${data['cliente_id']} - ${data['cliente_nombre']}');
      debugPrint('   Monto Pagado: Bs. ${data['monto']}');
      debugPrint('   Saldo Restante: Bs. ${data['saldo_restante']}');
      debugPrint('   Método: ${data['metodo_pago']}');
      _creditoController.add({
        'type': 'pago_registrado',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventCreditoPagoRegistrado, data);
    });

    // ✅ FASE 3: Notificaciones Recurrentes (desde Scheduler + Socket.IO)
    // Evento global para TODOS los clientes
    _socket!.on(WebSocketConfig.eventNotificacionRecurrente, (data) {
      debugPrint('📢 NOTIFICACIÓN RECURRENTE RECIBIDA');
      debugPrint('   ID: ${data['id']}');
      debugPrint('   Título: ${data['titulo']}');
      debugPrint('   Descripción: ${data['descripcion']}');
      debugPrint('   Tipo: ${data['tipo']}');
      debugPrint('   Enviada en: ${data['enviada_en']}');
      _notificacionRecurrenteController.add({
        'type': 'recurrente',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventNotificacionRecurrente, data);
    });

    // ✅ NUEVO: Eventos de Préstamos
    // Notificación cuando se crea un préstamo a cliente
    _socket!.on('prestamo.cliente.creado', (data) {
      debugPrint('🎁 PRÉSTAMO A CLIENTE CREADO');
      debugPrint('   ID: ${data['id']}');
      debugPrint('   Cliente: ${data['cliente_nombre']}');
      debugPrint('   Cantidad: ${data['cantidad']}');
      debugPrint('   Creador: ${data['creador']?['name']}');
      _prestamoController.add({
        'type': 'cliente_creado',
        'data': data,
      });
      _handleEvent('prestamo.cliente.creado', data);
    });

    // Notificación cuando se crea un préstamo a proveedor (no se escuchaba)
    _socket!.on(WebSocketConfig.eventPrestamoProveedorCreado, (data) {
      debugPrint('🎁 PRÉSTAMO A PROVEEDOR CREADO: ${data['titulo']}');
      _prestamoController.add({
        'type': 'proveedor_creado',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventPrestamoProveedorCreado, data);
    });

    // Notificación cuando se crea un préstamo a evento
    _socket!.on('prestamo.evento.creado', (data) {
      debugPrint('🎁 PRÉSTAMO A EVENTO CREADO');
      debugPrint('   ID: ${data['id']}');
      debugPrint('   Evento: ${data['nombre_evento']}');
      debugPrint('   Cantidad: ${data['cantidad']}');
      debugPrint('   Creador: ${data['creador']?['name']}');
      _prestamoController.add({
        'type': 'evento_creado',
        'data': data,
      });
      _handleEvent('prestamo.evento.creado', data);
    });

    // ✅ NUEVO: Notificación cuando se anula un préstamo a cliente
    _socket!.on(WebSocketConfig.eventPrestamoClienteAnulado, (data) {
      debugPrint('❌ PRÉSTAMO A CLIENTE ANULADO');
      debugPrint('   ID: ${data['id']}');
      debugPrint('   Cliente: ${data['cliente_nombre']}');
      debugPrint('   Cantidad: ${data['cantidad']}');
      debugPrint('   Razón: ${data['razon_anulacion'] ?? "Sin razón especificada"}');
      debugPrint('   Anulado por: ${data['anulador_nombre']}');
      _prestamoController.add({
        'type': 'cliente_anulado',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventPrestamoClienteAnulado, data);
    });

    // ✅ NUEVO: Notificación cuando se anula un préstamo a evento
    _socket!.on(WebSocketConfig.eventPrestamoEventoAnulado, (data) {
      debugPrint('❌ PRÉSTAMO A EVENTO ANULADO');
      debugPrint('   ID: ${data['id']}');
      debugPrint('   Evento: ${data['nombre_evento']}');
      debugPrint('   Cantidad: ${data['cantidad']}');
      debugPrint('   Razón: ${data['razon_anulacion'] ?? "Sin razón especificada"}');
      debugPrint('   Anulado por: ${data['anulador_nombre']}');
      _prestamoController.add({
        'type': 'evento_anulado',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventPrestamoEventoAnulado, data);
    });

    // ✅ NUEVO: Notificación cuando se anula un préstamo a proveedor
    _socket!.on(WebSocketConfig.eventPrestamoProveedorAnulado, (data) {
      debugPrint('❌ PRÉSTAMO A PROVEEDOR ANULADO');
      debugPrint('   ID: ${data['id']}');
      debugPrint('   Proveedor: ${data['proveedor_nombre']}');
      debugPrint('   Cantidad: ${data['cantidad']}');
      debugPrint('   Razón: ${data['razon_anulacion'] ?? "Sin razón especificada"}');
      debugPrint('   Anulado por: ${data['anulador_nombre']}');
      _prestamoController.add({
        'type': 'proveedor_anulado',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventPrestamoProveedorAnulado, data);
    });

    // ✅ NUEVO: Notificación cuando se registra una devolución de préstamo a cliente
    _socket!.on(WebSocketConfig.eventDevolucionClienteRegistrada, (data) {
      debugPrint('🔄 DEVOLUCIÓN DE PRÉSTAMO A CLIENTE REGISTRADA');
      debugPrint('   ID: ${data['id']}');
      debugPrint('   Cliente: ${data['cliente_nombre']}');
      debugPrint('   Cantidad: ${data['cantidad_devuelto']}');
      debugPrint('   Registrado por: ${data['registrado_por']}');
      _devolucionController.add({
        'type': 'cliente_registrada',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventDevolucionClienteRegistrada, data);
    });

    // ✅ NUEVO: Notificación cuando se anula una devolución de préstamo a cliente
    _socket!.on(WebSocketConfig.eventDevolucionClienteAnulada, (data) {
      debugPrint('⚠️ DEVOLUCIÓN DE PRÉSTAMO A CLIENTE ANULADA');
      debugPrint('   ID: ${data['id']}');
      debugPrint('   Cliente: ${data['cliente_nombre']}');
      debugPrint('   Cantidad: ${data['cantidad_devuelto']}');
      debugPrint('   Razón: ${data['razon_anulacion'] ?? "Sin razón especificada"}');
      debugPrint('   Anulado por: ${data['anulado_por']}');
      _devolucionController.add({
        'type': 'cliente_anulada',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventDevolucionClienteAnulada, data);
    });

    // ✅ NUEVO: Notificación cuando se registra una devolución de préstamo a evento (desde WebSocket)
    _socket!.on(WebSocketConfig.eventDevolucionEventoRegistrada, (data) {
      debugPrint('🔄 DEVOLUCIÓN DE PRÉSTAMO A EVENTO REGISTRADA');
      debugPrint('   ID: ${data['id']}');
      debugPrint('   Evento: ${data['nombre_evento']}');
      debugPrint('   Cantidad: ${data['cantidad_devuelto']}');
      debugPrint('   Registrado por: ${data['registrado_por']}');
      _devolucionController.add({
        'type': 'evento_registrada',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventDevolucionEventoRegistrada, data);
    });

    // ✅ NUEVO: Notificación cuando se anula una devolución de préstamo a evento
    _socket!.on(WebSocketConfig.eventDevolucionEventoAnulada, (data) {
      debugPrint('⚠️ DEVOLUCIÓN DE PRÉSTAMO A EVENTO ANULADA');
      debugPrint('   ID: ${data['id']}');
      debugPrint('   Evento: ${data['nombre_evento']}');
      debugPrint('   Cantidad: ${data['cantidad_devuelto']}');
      debugPrint('   Razón: ${data['razon_anulacion'] ?? "Sin razón especificada"}');
      debugPrint('   Anulado por: ${data['anulado_por']}');
      _devolucionController.add({
        'type': 'evento_anulada',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventDevolucionEventoAnulada, data);
    });

    // ✅ NUEVO: Notificación cuando se registra una devolución de préstamo a proveedor
    _socket!.on(WebSocketConfig.eventDevolucionProveedorRegistrada, (data) {
      debugPrint('🔄 DEVOLUCIÓN DE PRÉSTAMO A PROVEEDOR REGISTRADA');
      debugPrint('   ID: ${data['id']}');
      debugPrint('   Proveedor: ${data['proveedor_nombre']}');
      debugPrint('   Cantidad: ${data['cantidad_devuelto']}');
      debugPrint('   Registrado por: ${data['registrado_por']}');
      _devolucionController.add({
        'type': 'proveedor_registrada',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventDevolucionProveedorRegistrada, data);
    });

    // ✅ NUEVO: Notificación cuando se anula una devolución de préstamo a proveedor
    _socket!.on(WebSocketConfig.eventDevolucionProveedorAnulada, (data) {
      debugPrint('⚠️ DEVOLUCIÓN DE PRÉSTAMO A PROVEEDOR ANULADA');
      debugPrint('   ID: ${data['id']}');
      debugPrint('   Proveedor: ${data['proveedor_nombre']}');
      debugPrint('   Cantidad: ${data['cantidad_devuelto']}');
      debugPrint('   Razón: ${data['razon_anulacion'] ?? "Sin razón especificada"}');
      debugPrint('   Anulado por: ${data['anulado_por']}');
      _devolucionController.add({
        'type': 'proveedor_anulada',
        'data': data,
      });
      _handleEvent(WebSocketConfig.eventDevolucionProveedorAnulada, data);
    });

    // ✅ NUEVO: Eventos de Devoluciones de Préstamos
    // Notificación cuando se registra una devolución a cliente
    _socket!.on('devolucion.registrada', (data) {
      debugPrint('🔄 DEVOLUCIÓN DE PRÉSTAMO A CLIENTE REGISTRADA');
      debugPrint('   Devolución ID: ${data['devolucion_id']}');
      debugPrint('   Préstamo: ${data['prestamo_numero']}');
      debugPrint('   Cliente: ${data['cliente']?['nombre']}');
      debugPrint('   Total Devuelto: ${data['total_devuelto']}');
      debugPrint('   Chofer: ${data['chofer']?['nombre']}');
      _devolucionController.add({
        'type': 'registrada',
        'data': data,
      });
      _handleEvent('devolucion.registrada', data);
    });

    // ✅ NUEVO: Notificación cuando se registra una devolución a evento
    debugPrint('📡 Registrando listener para: devolucion_evento.registrada');
    _socket!.on('devolucion_evento.registrada', (data) {
      debugPrint('🔄🔄🔄 ¡¡¡LISTENER DISPARADO!!! DEVOLUCIÓN DE PRÉSTAMO A EVENTO REGISTRADA');
      debugPrint('   Devolución ID: ${data['devolucion_id']}');
      debugPrint('   Prestamo ID: ${data['prestamo_id']}');
      debugPrint('   Evento: ${data['nombre_evento']}');
      debugPrint('   Cliente: ${data['cliente']?['nombre']}');
      debugPrint('   Total Devuelto: ${data['total_devuelto']}');
      debugPrint('   Chofer: ${data['chofer']?['nombre']}');
      debugPrint('🔄🔄🔄 Agregando a _devolucionController');
      _devolucionController.add({
        'type': 'evento_registrada',
        'data': data,
      });
      _handleEvent('devolucion_evento.registrada', data);
      debugPrint('🔄🔄🔄 Evento manejado correctamente');
    });

    // ✅ NUEVO: Notificación cuando se registra una devolución a proveedor
    debugPrint('📡 Registrando listener para: devolucion_proveedor.registrada');
    _socket!.on('devolucion_proveedor.registrada', (data) {
      debugPrint('🔄🔄🔄 ¡¡¡LISTENER DISPARADO!!! DEVOLUCIÓN DE PRÉSTAMO A PROVEEDOR REGISTRADA');
      debugPrint('   Devolución ID: ${data['devolucion_id']}');
      debugPrint('   Prestamo ID: ${data['prestamo_id']}');
      debugPrint('   Proveedor: ${data['proveedor']?['nombre']}');
      debugPrint('   Total Devuelto: ${data['total_devuelto']}');
      debugPrint('   Chofer: ${data['chofer']?['nombre']}');
      debugPrint('🔄🔄🔄 Agregando a _devolucionController');
      _devolucionController.add({
        'type': 'proveedor_registrada',
        'data': data,
      });
      _handleEvent('devolucion_proveedor.registrada', data);
      debugPrint('🔄🔄🔄 Evento manejado correctamente');
    });

    // ✅ NUEVO: Evento de nuevo stock disponible
    debugPrint('📡 Registrando listener para: stock.disponible');
    _socket!.on('stock.disponible', (data) {
      debugPrint('📦 ¡¡¡NUEVO STOCK DISPONIBLE!!!');
      debugPrint('   Título: ${data['titulo']}');
      debugPrint('   Compra: ${data['compra_numero']}');
      debugPrint('   Proveedor: ${data['proveedor']?['nombre']}');
      debugPrint('   Cantidad Productos: ${data['cantidad_productos']}');
      debugPrint('   Mostrar Cantidades: ${data['show_quantities'] ?? true}');
      _stockDisponibleController.add({
        'type': 'disponible',
        'data': data,
      });
      _handleEvent('stock.disponible', data);
      debugPrint('📦 Evento de stock manejado correctamente');
    });
  }

  /// Registrar callback para evento específico
  void on(String event, Function(dynamic) callback) {
    _eventHandlers[event] = callback;
  }

  /// Remover callback de evento
  void off(String event) {
    _eventHandlers.remove(event);
  }

  /// Manejar evento y ejecutar callback si existe
  void _handleEvent(String event, dynamic data) {
    if (_eventHandlers.containsKey(event)) {
      _eventHandlers[event]!(data);
    }
  }

  /// Desconectar del WebSocket
  void disconnect() {
    debugPrint('🔌 Desconectando WebSocket');
    _lastToken = null;
    _lastUserId = null;
    _lastUserType = null;
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    _isConnected = false;
    _reconnectionAttempts = 0;
    _connectionController.add(false);
  }

  /// ✅ NUEVO: Suscribirse a canales de rol después de autenticarse
  /// Emite evento 'subscribe' para unirse a las salas según el rol del usuario
  void _subscribeToRoleChannels(String userType) {
    final normalizedType = userType.toLowerCase().trim();
    final channelsToSubscribe = <String>[];

    // Mapear userType a canales de Socket.IO
    // Debe coincidir con los canales en auth.service.js del servidor
    switch (normalizedType) {
      case 'admin':
      case 'super admin':
        channelsToSubscribe.addAll(['admins', 'managers', 'cobradores']);
        break;
      case 'manager':
        channelsToSubscribe.addAll(['managers', 'admins']);
        break;
      case 'cajero':
        channelsToSubscribe.add('cajeros');
        channelsToSubscribe.add('admins'); // Cajeros también ven notificaciones admin
        break;
      case 'preventista':
        channelsToSubscribe.add('preventistas');
        break;
      case 'chofer':
      case 'driver':
        channelsToSubscribe.add('choferes');
        break;
      case 'cliente':
      case 'client':
        channelsToSubscribe.add('clients');
        break;
      case 'logistica':
      case 'logístico':
        channelsToSubscribe.add('logisticas');
        break;
      case 'cobrador':
        channelsToSubscribe.add('cobradores');
        break;
      default:
        if (normalizedType.isNotEmpty) {
          channelsToSubscribe.add('${normalizedType}s');
        }
    }

    // Emitir evento subscribe para cada canal
    debugPrint('\n📡 [NUEVO] Suscribiendo a ${channelsToSubscribe.length} canales de rol:');
    for (final channel in channelsToSubscribe) {
      _socket!.emit('subscribe', {
        'channel': channel,
      });
      debugPrint('   ✅ Suscripto a: $channel');
    }
    debugPrint('');
  }

  /// Limpiar recursos
  void dispose() {
    disconnect();
    _proformaController.close();
    _coordinacionController.close();
    _stockController.close();
    _envioController.close();
    _ubicacionController.close();
    _rutaController.close();
    _entregaController.close();
    _cargoController.close();
    _ventaController.close();
    _creditoController.close();
    _notificacionRecurrenteController.close();
    _prestamoController.close();
    _devolucionController.close();
    _stockDisponibleController.close();
    _connectionController.close();
    _eventHandlers.clear();
  }
}
