import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import '../models/api_response.dart';
import '../models/entrega.dart';
import '../models/estadisticas_chofer.dart';
import '../models/ubicacion_tracking.dart';
import '../models/venta.dart';
import '../models/producto_agrupado.dart';
import '../models/recorrido.dart';
import 'api_service.dart';
import 'pedido_service.dart' show PersonasParaFiltrar, leerPersonasParaFiltrar;

class EntregaService {
  final ApiService _apiService = ApiService();

  // ✅ NUEVO: Obtener estadísticas rápidas del chofer (optimizado para dashboard)
  Future<ApiResponse<EstadisticasChofer>> obtenerEstadisticas() async {
    try {
      final response = await _apiService.get('/chofer/estadisticas');

      final data = response.data as Map<String, dynamic>;

      if (data['data'] == null) {
        return ApiResponse(
          success: false,
          message: 'Sin datos de estadísticas',
        );
      }

      final estadisticas = EstadisticasChofer.fromJson(
        data['data'] as Map<String, dynamic>,
      );

      debugPrint(
        '📊 [ENTREGA_SERVICE] Estadísticas obtenidas: ${estadisticas.totalEntregas} entregas',
      );

      return ApiResponse(
        success: true,
        data: estadisticas,
        message: 'Estadísticas obtenidas exitosamente',
      );
    } on DioException catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error al obtener estadísticas: ${e.message}',
      );
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error inesperado: ${e.toString()}',
      );
    }
  }

  /// Una página de las entregas del chofer, la última primero. Al
  /// preventista el servidor le da también las que llevan sus ventas, y a un
  /// administrador, las de todos.
  Future<ApiResponse<PaginaEntregas>> obtenerEntregas(
    FiltroEntregas filtro,
  ) async {
    try {
      final response = await _apiService.get(
        '/chofer/trabajos',
        queryParameters: filtro.parametros,
      );
      final datos = response.data as Map<String, dynamic>;
      if (datos['success'] == true) {
        final pagina = datos['pagination'] as Map<String, dynamic>;
        return ApiResponse(
          success: true,
          message: '',
          data: (
            entregas: [
              for (final entrega in datos['data'] as List)
                Entrega.fromJson(entrega),
            ],
            total: pagina['total'] as int,
            hayMas: (pagina['last_page'] as int) > filtro.pagina,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error al obtener las entregas: $e');
    }
    return ApiResponse(
      success: false,
      message: 'Revisa tu conexión e intenta de nuevo',
    );
  }

  /// Preventistas y quienes crearon entregas, para filtrar. null si falló.
  Future<PersonasParaFiltrar?> getPersonasFiltro() async {
    try {
      final response = await _apiService.get(
        '/chofer/trabajos/filtros/personas',
      );
      return leerPersonasParaFiltrar(response.statusCode, response.data);
    } catch (e) {
      debugPrint('⚠️ No se pudieron cargar las personas para filtrar: $e');
      return null;
    }
  }

  /// Camino desde el almacén a las ventas que faltan o, con [ventaId], a esa.
  Future<ApiResponse<Recorrido>> obtenerRecorrido(
    int entregaId, {
    int? ventaId,
  }) async {
    String? motivo;
    try {
      final response = await _apiService.get(
        '/chofer/entregas/$entregaId/recorrido',
        queryParameters: {'venta_id': ?ventaId},
      );
      return ApiResponse(
        success: true,
        message: '',
        data: Recorrido.fromJson(response.data['data'] as Map<String, dynamic>),
      );
    } on DioException catch (e) {
      // El servidor dice por qué no se pudo
      if (e.response?.statusCode == 422) {
        motivo = (e.response?.data as Map?)?['message'] as String?;
      }
      debugPrint('Error al obtener el recorrido: $e');
    } catch (e) {
      debugPrint('Error al leer el recorrido: $e');
    }
    return ApiResponse(
      success: false,
      message: motivo ?? 'No se pudo calcular el recorrido. Revisa tu conexión',
    );
  }

  /// Dónde queda el almacén. null si no se pudo saber.
  Future<LatLng?> obtenerPuntoSalida() async {
    try {
      final response = await _apiService.get('/chofer/punto-salida');
      final datos = response.data['data'] as Map<String, dynamic>;
      return LatLng(
        (datos['lat'] as num).toDouble(),
        (datos['lng'] as num).toDouble(),
      );
    } catch (e) {
      debugPrint('Error al obtener la ubicación del almacén: $e');
      return null;
    }
  }

  // Obtener una entrega por ID
  Future<ApiResponse<Entrega>> obtenerEntrega(int entregaId) async {
    try {
      final response = await _apiService.get('/chofer/entregas/$entregaId');

      final responseData = _cuerpo(response);

      try {
        // ✅ NUEVO: Obtener datos de entrega
        final entregaData = responseData['data'] as Map<String, dynamic>;

        // ✅ NUEVO: Agregar productos si vienen en la respuesta
        if (responseData['productos'] is List) {
          entregaData['productos'] = responseData['productos'];
        }

        // ✅ NUEVO: Agregar localidades si vienen en la respuesta
        if (responseData['localidades'] is Map<String, dynamic>) {
          entregaData['localidades'] = responseData['localidades'];
        }

        final entrega = Entrega.fromJson(entregaData);

        return ApiResponse(
          success: true,
          data: entrega,
          message: 'Entrega obtenida exitosamente',
        );
      } catch (parseError) {
        debugPrint('❌ Error parseando JSON de entrega: $parseError');
        debugPrint('📦 Datos recibidos: ${responseData['data']}');
        return ApiResponse(
          success: false,
          message:
              'Error al parsear datos de entrega: ${parseError.toString()}',
        );
      }
    } on DioException catch (e) {
      return ApiResponse(success: false, message: _mensaje(e));
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error inesperado: ${e.toString()}',
      );
    }
  }

  // Iniciar ruta (cambiar estado a EN_RUTA)
  Future<ApiResponse<Entrega>> iniciarRuta(
    int entregaId, {
    required double latitud,
    required double longitud,
  }) async {
    try {
      final data = {'latitud': latitud, 'longitud': longitud};

      final response = await _apiService.post(
        '/chofer/entregas/$entregaId/iniciar-ruta',
        data: data,
      );

      final responseData = _cuerpo(response);
      final entrega = Entrega.fromJson(
        responseData['data'] as Map<String, dynamic>,
      );

      return ApiResponse(
        success: true,
        data: entrega,
        message: 'Ruta iniciada exitosamente',
      );
    } on DioException catch (e) {
      return ApiResponse(success: false, message: _mensaje(e));
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error inesperado: ${e.toString()}',
      );
    }
  }

  // Actualizar estado de entrega
  Future<ApiResponse<Entrega>> actualizarEstado(
    int entregaId, {
    required String estado,
    String? comentario,
  }) async {
    try {
      final data = {
        'estado': estado,
        if (comentario != null) 'comentario': comentario,
      };

      final response = await _apiService.post(
        '/chofer/entregas/$entregaId/actualizar-estado',
        data: data,
      );

      final responseData = _cuerpo(response);
      final entrega = Entrega.fromJson(
        responseData['data'] as Map<String, dynamic>,
      );

      return ApiResponse(
        success: true,
        data: entrega,
        message: 'Estado actualizado exitosamente',
      );
    } on DioException catch (e) {
      return ApiResponse(success: false, message: _mensaje(e));
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error inesperado: ${e.toString()}',
      );
    }
  }

  // Marcar llegada a destino
  Future<ApiResponse<Entrega>> marcarLlegada(
    int entregaId, {
    required double latitud,
    required double longitud,
  }) async {
    try {
      final data = {'latitud': latitud, 'longitud': longitud};

      final response = await _apiService.post(
        '/chofer/entregas/$entregaId/marcar-llegada',
        data: data,
      );

      final responseData = response.data as Map<String, dynamic>;

      // Verificar si la respuesta contiene un mensaje de error del backend
      if (responseData['success'] == false) {
        return ApiResponse(
          success: false,
          message:
              responseData['message'] as String? ?? 'Error al marcar llegada',
        );
      }

      // Si no hay campo 'data', intentar recargar la entrega
      if (responseData['data'] == null) {
        debugPrint(
          '⚠️ Backend no retornó datos completos, recargando entrega...',
        );
        final entregaResponse = await obtenerEntrega(entregaId);
        return entregaResponse;
      }

      final entrega = Entrega.fromJson(
        responseData['data'] as Map<String, dynamic>,
      );

      return ApiResponse(
        success: true,
        data: entrega,
        message: 'Llegada marcada exitosamente',
      );
    } on DioException catch (e) {
      // Intentar extraer mensaje de error del backend
      String errorMessage = 'Error al marcar llegada: ${e.message}';

      if (e.response?.data is Map<String, dynamic>) {
        final errorData = e.response?.data as Map<String, dynamic>;
        errorMessage = errorData['message'] as String? ?? errorMessage;
      }

      return ApiResponse(success: false, message: errorMessage);
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error inesperado: ${e.toString()}',
      );
    }
  }

  // Confirmar entrega con firma y fotos
  // Si ventaId viene, confirma UNA VENTA específica
  // Si no viene, confirma TODA la entrega
  Future<ApiResponse<Entrega>> confirmarEntrega(
    int entregaId, {
    int? ventaId,
    String? firmaBase64,
    List<String>? fotosBase64,
    String? observaciones,
    // ✅ Estado de venta (ENTREGADA o CANCELADA)
    String? estadoVenta,
    // ✅ FASE 1: Confirmación de Pago
    String? estadoPago, // PAGADO, PARCIAL, NO_PAGADO
    double? montoRecibido, // Dinero recibido
    int? tipoPagoId, // FK a tipos_pago
    String? motivoNoPago, // Motivo si NO pagó
    // ✅ FASE 2: Foto de comprobante
    String? fotoComprobanteBase64, // Base64 foto del dinero o comprobante
  }) async {
    try {
      final data = {
        if (firmaBase64 != null) 'firma_digital_base64': firmaBase64,
        if (observaciones != null) 'observaciones': observaciones,
        if (fotosBase64 != null) 'fotos': fotosBase64,
        // ✅ Estado de venta
        if (estadoVenta != null) 'estado_venta': estadoVenta,
        // ✅ FASE 1: Pago
        if (estadoPago != null) 'estado_pago': estadoPago,
        if (montoRecibido != null) 'monto_recibido': montoRecibido,
        if (tipoPagoId != null) 'tipo_pago_id': tipoPagoId,
        if (motivoNoPago != null) 'motivo_no_pago': motivoNoPago,
        // ✅ FASE 2: Foto de comprobante
        if (fotoComprobanteBase64 != null)
          'foto_comprobante': fotoComprobanteBase64,
      };

      // Construir ruta dinámicamente según si es venta específica o entrega completa
      final endpoint = ventaId != null
          ? '/chofer/entregas/$entregaId/ventas/$ventaId/confirmar-entrega'
          : '/chofer/entregas/$entregaId/confirmar-entrega';

      final response = await _apiService.post(endpoint, data: data);

      final responseData = response.data as Map<String, dynamic>;
      debugPrint(
        '📍 [ENTREGA_SERVICE] Respuesta confirmarEntrega: $responseData',
      );

      // ✅ Verificar si el backend retornó error (success: false)
      final isSuccess = responseData['success'] as bool? ?? false;
      if (!isSuccess) {
        final errorMessage =
            responseData['message'] as String? ??
            (ventaId != null
                ? 'Error al confirmar venta'
                : 'Error al confirmar entrega');
        return ApiResponse(success: false, message: errorMessage);
      }

      // ✅ Solo parsear entrega si success es true
      final entrega = Entrega.fromJson(
        responseData['data'] as Map<String, dynamic>,
      );

      return ApiResponse(
        success: true,
        data: entrega,
        message: ventaId != null
            ? 'Venta confirmada exitosamente'
            : 'Entrega confirmada exitosamente',
      );
    } on DioException catch (e) {
      // Intentar extraer el mensaje de error del backend
      String errorMessage = e.message ?? 'Error desconocido';

      if (e.response != null && e.response!.data is Map<String, dynamic>) {
        final responseData = e.response!.data as Map<String, dynamic>;
        errorMessage = responseData['message'] as String? ?? errorMessage;
      }

      return ApiResponse(success: false, message: errorMessage);
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error inesperado: ${e.toString()}',
      );
    }
  }

  // Reportar novedad
  Future<ApiResponse<Entrega>> reportarNovedad(
    int entregaId, {
    required String motivo,
    String? descripcion,
    String? fotoBase64,
  }) async {
    try {
      final data = {
        'motivo': motivo,
        if (descripcion != null) 'descripcion': descripcion,
        if (fotoBase64 != null) 'foto': fotoBase64,
      };

      final response = await _apiService.post(
        '/chofer/entregas/$entregaId/reportar-novedad',
        data: data,
      );

      final responseData = response.data as Map<String, dynamic>;
      final entrega = Entrega.fromJson(
        responseData['data'] as Map<String, dynamic>,
      );

      return ApiResponse(
        success: true,
        data: entrega,
        message: 'Novedad reportada exitosamente',
      );
    } on DioException catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error al reportar novedad: ${e.message}',
      );
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error inesperado: ${e.toString()}',
      );
    }
  }

  // Registrar ubicación
  Future<ApiResponse<UbicacionTracking>> registrarUbicacion(
    int entregaId, {
    required double latitud,
    required double longitud,
    double? velocidad,
    double? rumbo,
    double? altitud,
    double? precision,
    String? evento,
  }) async {
    try {
      final data = {
        'latitud': latitud,
        'longitud': longitud,
        if (velocidad != null) 'velocidad': velocidad,
        if (rumbo != null) 'rumbo': rumbo,
        if (altitud != null) 'altitud': altitud,
        if (precision != null) 'precision': precision,
        if (evento != null) 'evento': evento,
      };

      final response = await _apiService.post(
        '/chofer/entregas/$entregaId/ubicacion',
        data: data,
      );

      final responseData = response.data as Map<String, dynamic>;
      final ubicacion = UbicacionTracking.fromJson(
        responseData['data'] as Map<String, dynamic>,
      );

      return ApiResponse(
        success: true,
        data: ubicacion,
        message: 'Ubicación registrada exitosamente',
      );
    } on DioException catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error al registrar ubicación: ${e.message}',
      );
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error inesperado: ${e.toString()}',
      );
    }
  }

  // Obtener historial de ubicaciones de una entrega
  Future<ApiResponse<List<UbicacionTracking>>> obtenerUbicaciones(
    int entregaId, {
    int limite = 50,
  }) async {
    try {
      final params = {'limite': limite};

      final response = await _apiService.get(
        '/tracking/ubicaciones/$entregaId',
        queryParameters: params,
      );

      // La respuesta de Dio tiene estructura: {success: true, data: {entrega_id, ubicaciones: []}}
      final responseData = response.data as Map<String, dynamic>? ?? {};
      final backendSuccess = responseData['success'] as bool? ?? false;
      final backendData = responseData['data'] as Map<String, dynamic>? ?? {};

      debugPrint('📍 [ENTREGA_SERVICE] Backend success: $backendSuccess');
      debugPrint(
        '📍 [ENTREGA_SERVICE] Backend data keys: ${backendData.keys.toList()}',
      );

      if (backendSuccess && backendData.isNotEmpty) {
        final ubicacionesList = backendData['ubicaciones'] as List? ?? [];
        debugPrint(
          '📍 [ENTREGA_SERVICE] Ubicaciones encontradas: ${ubicacionesList.length}',
        );

        final ubicaciones = ubicacionesList
            .map((u) => UbicacionTracking.fromJson(u as Map<String, dynamic>))
            .toList();

        return ApiResponse(
          success: true,
          data: ubicaciones,
          message: 'Ubicaciones obtenidas exitosamente',
        );
      } else {
        debugPrint(
          '📍 [ENTREGA_SERVICE] Backend retornó sin datos o sin éxito',
        );
        return ApiResponse(
          success:
              true, // Devolvemos success=true aunque no hay datos (para no blocar el flujo)
          data: [],
          message: 'Sin ubicaciones disponibles',
        );
      }
    } on DioException catch (e) {
      debugPrint('❌ [ENTREGA_SERVICE] DioException: ${e.message}');
      return ApiResponse(
        success: false,
        message: 'Error al obtener ubicaciones: ${e.message}',
      );
    } catch (e) {
      debugPrint('❌ [ENTREGA_SERVICE] Error general: $e');
      return ApiResponse(
        success: false,
        message: 'Error inesperado: ${e.toString()}',
      );
    }
  }

  // Obtener última ubicación
  Future<ApiResponse<UbicacionTracking>> obtenerUltimaUbicacion(
    int entregaId,
  ) async {
    try {
      final response = await _apiService.get(
        '/tracking/ultima-ubicacion/$entregaId',
      );

      final responseData = response.data as Map<String, dynamic>;
      final ubicacion = UbicacionTracking.fromJson(
        responseData['data'] as Map<String, dynamic>,
      );

      return ApiResponse(
        success: true,
        data: ubicacion,
        message: 'Última ubicación obtenida',
      );
    } on DioException catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error al obtener última ubicación: ${e.message}',
      );
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error inesperado: ${e.toString()}',
      );
    }
  }

  // Calcular ETA
  Future<ApiResponse<Map<String, dynamic>>> calcularETA(
    int entregaId, {
    required double latDestino,
    required double lngDestino,
    double velocidadPromedio = 40,
  }) async {
    try {
      final params = {
        'entrega_id': entregaId,
        'lat_destino': latDestino,
        'lng_destino': lngDestino,
        'velocidad_promedio': velocidadPromedio,
      };

      final response = await _apiService.get(
        '/tracking/calcular-eta',
        queryParameters: params,
      );

      return ApiResponse(
        success: true,
        data: response.data as Map<String, dynamic>,
        message: 'ETA calculada exitosamente',
      );
    } on DioException catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error al calcular ETA: ${e.message}',
      );
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error inesperado: ${e.toString()}',
      );
    }
  }

  // Obtener historial de estados
  Future<ApiResponse<List<EntregaEstadoHistorial>>> obtenerHistorialEstados(
    int entregaId,
  ) async {
    try {
      final response = await _apiService.get(
        '/chofer/entregas/$entregaId/historial-estados',
      );

      final historial = (response.data['data'] as List)
          .map(
            (h) => EntregaEstadoHistorial.fromJson(h as Map<String, dynamic>),
          )
          .toList();

      return ApiResponse(
        success: true,
        data: historial,
        message: 'Historial obtenido exitosamente',
      );
    } on DioException catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error al obtener historial: ${e.message}',
      );
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error inesperado: ${e.toString()}',
      );
    }
  }

  // ========== MÉTODOS DE CARGA/CONFIRMACIÓN ==========

  /// Confirmar que una venta ha sido cargada en la entrega
  /// Usado en el flujo PREPARACION_CARGA o EN_CARGA
  Future<ApiResponse<Entrega>> confirmarVentaCargada(
    int entregaId,
    int ventaId, {
    String? notas,
  }) async {
    try {
      final payload = {if (notas != null) 'notas': notas};

      final response = await _apiService.post(
        '/entregas/$entregaId/confirmar-venta/$ventaId',
        data: payload,
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        // Backend devolvió éxito, aunque puede que no devuelva la entrega completa
        // En ese caso, obtenemos la entrega actualizada con una llamada adicional
        try {
          final entregaCompleta = await obtenerEntrega(entregaId);
          if (entregaCompleta.success && entregaCompleta.data != null) {
            return ApiResponse(
              success: true,
              data: entregaCompleta.data,
              message: 'Venta confirmada como cargada',
            );
          }
        } catch (_) {
          // Si no podemos obtener la entrega, retornamos éxito de todas formas
        }

        // Fallback: retornar éxito aunque no tengamos la entrega completa
        return ApiResponse(
          success: true,
          data: null,
          message: 'Venta confirmada como cargada',
        );
      } else {
        return ApiResponse(
          success: false,
          message: response.data['message'] ?? 'Error al confirmar venta',
        );
      }
    } on DioException catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error al confirmar venta: ${e.message}',
      );
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error inesperado: ${e.toString()}',
      );
    }
  }

  /// Obtener progreso de carga de una entrega
  /// Devuelve { confirmadas, total, pendientes, porcentaje, completado }
  Future<ApiResponse<Map<String, dynamic>>> obtenerProgresoEntrega(
    int entregaId,
  ) async {
    try {
      final response = await _apiService.get('/entregas/$entregaId/progreso');

      final progreso = response.data['data'] as Map<String, dynamic>;
      return ApiResponse(
        success: true,
        data: progreso,
        message: 'Progreso obtenido exitosamente',
      );
    } on DioException catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error al obtener progreso: ${e.message}',
      );
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error inesperado: ${e.toString()}',
      );
    }
  }

  /// La carga está completa: la entrega y sus ventas pasan a EN_TRANSITO.
  Future<ApiResponse<Entrega>> confirmarCargoCompleto(int entregaId) async {
    try {
      final response = await _apiService.post(
        '/entregas/$entregaId/listo-para-entrega',
        data: {},
      );
      return ApiResponse(
        success: true,
        data: Entrega.fromJson(
          _cuerpo(response)['data'] as Map<String, dynamic>,
        ),
        message: 'Carga confirmada',
      );
    } on DioException catch (e) {
      return ApiResponse(success: false, message: _mensaje(e));
    } catch (e) {
      debugPrint('❌ Error confirmando la carga: $e');
      return ApiResponse(
        success: false,
        message: 'No se pudo confirmar la carga',
      );
    }
  }

  /// Desmarcar una venta como cargada (en caso de error)
  Future<ApiResponse<Entrega>> desmarcarVentaCargada(
    int entregaId,
    int ventaId,
  ) async {
    try {
      final response = await _apiService.delete(
        '/entregas/$entregaId/confirmar-venta/$ventaId',
      );

      if (response.statusCode == 200 || response.statusCode == 204) {
        // Backend devolvió éxito, aunque puede que no devuelva la entrega completa
        // En ese caso, obtenemos la entrega actualizada con una llamada adicional
        try {
          final entregaCompleta = await obtenerEntrega(entregaId);
          if (entregaCompleta.success && entregaCompleta.data != null) {
            return ApiResponse(
              success: true,
              data: entregaCompleta.data,
              message: 'Venta desmarcada correctamente',
            );
          }
        } catch (_) {
          // Si no podemos obtener la entrega, retornamos éxito de todas formas
        }

        // Fallback: retornar éxito aunque no tengamos la entrega completa
        return ApiResponse(
          success: true,
          data: null,
          message: 'Venta desmarcada correctamente',
        );
      } else {
        return ApiResponse(
          success: false,
          message: response.data['message'] ?? 'Error al desmarcar venta',
        );
      }
    } on DioException catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error al desmarcar venta: ${e.message}',
      );
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error inesperado: ${e.toString()}',
      );
    }
  }

  /// Registra cómo fue la visita a una venta o, con [visitaId], corrige una ya
  /// registrada.
  Future<ApiResponse<void>> guardarVisita({
    required int entregaId,
    required int ventaId,
    int? visitaId,
    required Map<String, dynamic> datos,
  }) async {
    try {
      _cuerpo(
        visitaId == null
            ? await _apiService.post(
                '/chofer/entregas/$entregaId/ventas/$ventaId/crear-confirmacion',
                data: datos,
              )
            : await _apiService.put(
                '/chofer/confirmaciones/$visitaId',
                data: datos,
              ),
      );
      return ApiResponse(success: true, message: '');
    } on DioException catch (e) {
      return ApiResponse(success: false, message: _mensaje(e));
    }
  }

  /// Elimina lo registrado en una visita.
  Future<ApiResponse<void>> eliminarVisita({
    required int ventaId,
    required int visitaId,
  }) async {
    try {
      _cuerpo(
        await _apiService.delete(
          '/chofer/ventas/$ventaId/confirmaciones/$visitaId',
        ),
      );
      return ApiResponse(success: true, message: '');
    } on DioException catch (e) {
      return ApiResponse(success: false, message: _mensaje(e));
    }
  }

  /// Finalizar entrega (marcar como ENTREGADA cuando todas las ventas están entregadas)
  ///
  /// POST /api/chofer/entregas/{id}/finalizar-entrega
  ///
  /// Parámetros (todos opcionales):
  /// - firma_digital_base64: String - Firma digital en base64
  /// - fotos: List<String> - Fotos en base64
  /// - observaciones: String - Observaciones finales
  /// - monto_recolectado: double - Dinero recolectado
  ///
  /// Respuesta:
  /// - Entrega actualizada con estado_entrega_id = ENTREGADO
  /// - Validación: Todas las ventas deben estar ENTREGADAS o CANCELADAS
  Future<ApiResponse<Entrega>> finalizarEntrega(
    int entregaId, {
    String? firmaBase64,
    List<String>? fotosBase64,
    String? observaciones,
    double? montoRecolectado,
  }) async {
    try {
      final data = <String, dynamic>{
        if (firmaBase64 != null && firmaBase64.isNotEmpty)
          'firma_digital_base64': firmaBase64,
        if (fotosBase64 != null && fotosBase64.isNotEmpty) 'fotos': fotosBase64,
        if (observaciones != null && observaciones.isNotEmpty)
          'observaciones': observaciones,
        if (montoRecolectado != null) 'monto_recolectado': montoRecolectado,
      };

      final response = await _apiService.post(
        '/chofer/entregas/$entregaId/finalizar-entrega',
        data: data,
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final entrega = Entrega.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
        return ApiResponse(
          success: true,
          data: entrega,
          message:
              response.data['message'] ?? 'Entrega finalizada correctamente',
        );
      } else {
        return ApiResponse(
          success: false,
          message: response.data['message'] ?? 'Error al finalizar entrega',
        );
      }
    } on DioException catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error al finalizar entrega: ${e.message}',
      );
    } catch (e) {
      return ApiResponse(
        success: false,
        message: 'Error inesperado: ${e.toString()}',
      );
    }
  }

  // ✅ FASE 2: Obtener tipos de pago desde la API
  Future<ApiResponse<List<Map<String, dynamic>>>> obtenerTiposPago() async {
    try {
      final response = await _apiService.get('/tipos-pago');

      final responseData = response.data as Map<String, dynamic>;

      final isSuccess = responseData['success'] as bool? ?? false;
      if (!isSuccess) {
        final errorMessage =
            responseData['message'] as String? ??
            'Error al obtener tipos de pago';
        return ApiResponse(success: false, message: errorMessage);
      }

      // Parsear respuesta esperada: { success: true, data: [{id, codigo, nombre}, ...] }
      final tiposPagoData = responseData['data'] as List? ?? [];
      final tiposPago = tiposPagoData
          .map(
            (item) => {
              'id': item['id'],
              'codigo': item['codigo'],
              'nombre': item['nombre'],
            },
          )
          .toList();

      return ApiResponse(
        success: true,
        message: 'Tipos de pago obtenidos',
        data: tiposPago,
      );
    } on DioException catch (e) {
      debugPrint('Error en obtenerTiposPago: ${e.message}');
      return ApiResponse(
        success: false,
        message: 'Error al obtener tipos de pago: ${e.message}',
      );
    } catch (e) {
      debugPrint('Error inesperado en obtenerTiposPago: $e');
      return ApiResponse(
        success: false,
        message: 'Error inesperado: ${e.toString()}',
      );
    }
  }

  /// 📦 Obtener productos agrupados de una entrega
  ///
  /// Consolida productos de múltiples ventas, sumando cantidades
  /// EJEMPLO:
  /// - Venta A: 2x ProductoA, 1x ProductoB
  /// - Venta B: 2x ProductoA, 2x ProductoB
  /// RESULTADO: 4x ProductoA, 3x ProductoB
  ///
  /// GET /api/entregas/{id}/productos-agrupados
  Future<ApiResponse<ProductosAgrupados>> obtenerProductosAgrupados(
    int entregaId,
  ) async {
    try {
      debugPrint(
        '📦 [ENTREGA_SERVICE] Obteniendo productos agrupados para entrega #$entregaId',
      );

      final response = await _apiService.get(
        '/entregas/$entregaId/productos-agrupados',
      );

      final data = _cuerpo(response);

      if (!data['success'] as bool) {
        return ApiResponse(
          success: false,
          message: data['message'] as String? ?? 'Error al obtener productos',
        );
      }

      final productosJson = data['data'] as Map<String, dynamic>;
      final productosAgrupados = ProductosAgrupados.fromJson(productosJson);

      debugPrint(
        '✅ [ENTREGA_SERVICE] Productos obtenidos: ${productosAgrupados.totalItems} tipos, ${productosAgrupados.cantidadTotal.toInt()} unidades',
      );

      return ApiResponse(
        success: true,
        data: productosAgrupados,
        message: 'Productos obtenidos exitosamente',
      );
    } on DioException catch (e) {
      debugPrint('❌ Error obteniendo productos agrupados: ${e.message}');
      return ApiResponse(success: false, message: _mensaje(e));
    } catch (e) {
      debugPrint('❌ Error inesperado: $e');
      return ApiResponse(
        success: false,
        message: 'Error inesperado: ${e.toString()}',
      );
    }
  }

  // ✅ NUEVO 2026-03-12: Obtener ventas resumidas con información de pagos
  /// Endpoint optimizado para el tab de Ventas en detalles de entrega
  /// Trae: Información básica de ventas + mini-resumen de pagos + historial de confirmaciones
  ///
  /// GET /api/entregas/{id}/ventas-resumidas
  Future<ApiResponse<VentasEntrega>> obtenerVentasResumidas(
    int entregaId,
  ) async {
    try {
      final response = await _apiService.get(
        '/entregas/$entregaId/ventas-resumidas',
      );
      final data = _cuerpo(response)['data'] as Map<String, dynamic>;
      final resumen = data['resumen_total'] as Map<String, dynamic>? ?? {};
      double monto(String campo) => double.tryParse('${resumen[campo]}') ?? 0;

      return ApiResponse(
        success: true,
        message: '',
        data: (
          ventas: [
            for (final venta in data['ventas'] as List? ?? const [])
              Venta.fromJson({
                ...venta as Map<String, dynamic>,
                'entrega_id': entregaId,
              }),
          ],
          cobros: (
            efectivo: monto('efectivo_registrado'),
            qr: monto('qr_registrado'),
            pendiente: monto('total_pendiente'),
            rechazado: monto('total_rechazado'),
          ),
        ),
      );
    } on DioException catch (e) {
      return ApiResponse(success: false, message: _mensaje(e));
    } catch (e) {
      debugPrint('❌ Error leyendo las ventas de la entrega: $e');
      return ApiResponse(
        success: false,
        message: 'No se pudieron leer las ventas',
      );
    }
  }

  /// Lo que respondió el servidor. Dio no falla con los 4xx: se revisa aquí.
  Map<String, dynamic> _cuerpo(Response<dynamic> respuesta) {
    if (respuesta.data case final Map<String, dynamic> cuerpo
        when cuerpo['success'] == true) {
      return cuerpo;
    }
    throw DioException.badResponse(
      statusCode: respuesta.statusCode ?? 0,
      requestOptions: respuesta.requestOptions,
      response: respuesta,
    );
  }

  /// Lo que dijo el servidor o, si no contestó, que falló la conexión.
  String _mensaje(DioException e) => switch (e.response?.data) {
    {'message': final String mensaje} when mensaje.isNotEmpty => mensaje,
    null => 'Revisa tu conexión e intenta de nuevo',
    _ => 'El servidor no pudo responder',
  };
}
