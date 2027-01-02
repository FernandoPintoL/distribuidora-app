import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../models/models.dart';
import 'api_service.dart';

/// Una persona elegible en los filtros de pedidos y ventas.
typedef PersonaFiltro = ({int id, String nombre});

/// Quiénes se pueden elegir en los filtros.
typedef PersonasParaFiltrar = ({
  List<PersonaFiltro> preventistas,
  List<PersonaFiltro> creadores,
});

/// Lee la respuesta de '/.../filtros/personas'. null si no vino bien.
PersonasParaFiltrar? leerPersonasParaFiltrar(int? estado, dynamic datos) {
  if (estado != 200 || datos is! Map || datos['data'] is! Map) return null;
  List<PersonaFiltro> lista(dynamic items) => [
    for (final item in items is List ? items : const [])
      if (item case {'id': final int id, 'name': final String nombre})
        (id: id, nombre: nombre),
  ];
  return (
    preventistas: lista(datos['data']['preventistas']),
    creadores: lista(datos['data']['creadores']),
  );
}

class PedidoService {
  final ApiService _apiService = ApiService();

  /// Valor del filtro "creado por" para los pedidos que hizo el propio cliente.
  static const creadorCliente = 0;

  /// Preventistas y creadores para filtrar. null si no se pudo cargar.
  Future<PersonasParaFiltrar?> getPersonasFiltro() async {
    try {
      final response = await _apiService.get('/proformas/filtros/personas');
      return leerPersonasParaFiltrar(response.statusCode, response.data);
    } catch (e) {
      debugPrint('⚠️ No se pudieron cargar las personas para filtrar: $e');
      return null;
    }
  }

  /// Crear una nueva proforma
  ///
  /// Parámetros:
  /// - clienteId: ID del cliente
  /// - items: Lista de items del carrito con formato {producto_id, cantidad, precio_unitario}
  /// - tipoEntrega: Tipo de entrega (DELIVERY o PICKUP) (REQUERIDO)
  /// - fechaProgramada: Fecha programada de entrega (REQUERIDO)
  /// - direccionId: ID de la dirección de entrega (REQUERIDO para DELIVERY, NULL para PICKUP)
  /// - horaInicio: Hora de inicio preferida (opcional)
  /// - horaFin: Hora de fin preferida (opcional)
  /// - observaciones: Observaciones adicionales (opcional)
  Future<ApiResponse<Pedido>> crearPedido({
    required int clienteId,
    required List<Map<String, dynamic>> items,
    required String tipoEntrega, // DELIVERY o PICKUP
    required DateTime fechaProgramada,
    int? direccionId, // null para PICKUP, required para DELIVERY
    TimeOfDay? horaInicio,
    TimeOfDay? horaFin,
    String? observaciones,
    String politicaPago = 'CONTRA_ENTREGA', // ✅ Política de pago
  }) async {
    try {
      // Preparar el cuerpo de la petición
      final Map<String, dynamic> requestBody = {
        'cliente_id': clienteId,
        'productos': items,
        'tipo_entrega': tipoEntrega, // NUEVO: Indicar si es DELIVERY o PICKUP
        'fecha_programada': fechaProgramada.toIso8601String(),
        'requiere_envio':
            tipoEntrega == 'DELIVERY', // ✅ Nuevo: indica si requiere envío
      };

      // Agregar dirección SOLO si es DELIVERY
      if (tipoEntrega == 'DELIVERY' && direccionId != null) {
        requestBody['direccion_entrega_solicitada_id'] = direccionId;
      }

      // Agregar campos opcionales si están presentes
      if (horaInicio != null) {
        requestBody['hora_inicio_preferida'] =
            '${horaInicio.hour.toString().padLeft(2, '0')}:${horaInicio.minute.toString().padLeft(2, '0')}';
      }

      if (horaFin != null) {
        requestBody['hora_fin_preferida'] =
            '${horaFin.hour.toString().padLeft(2, '0')}:${horaFin.minute.toString().padLeft(2, '0')}';
      }

      if (observaciones != null && observaciones.isNotEmpty) {
        requestBody['observaciones'] = observaciones;
      }

      // ✅ Agregar política de pago
      requestBody['politica_pago'] = politicaPago;
      debugPrint('💳 Política de pago: $politicaPago');

      debugPrint('📋 Creando proforma con ${items.length} productos');
      debugPrint('   Cliente ID: $clienteId');
      debugPrint('   Tipo de entrega: $tipoEntrega');
      debugPrint('   Requiere envío: ${tipoEntrega == 'DELIVERY'}');
      if (fechaProgramada != null) {
        debugPrint('   Fecha programada: ${fechaProgramada.toIso8601String()}');
      }
      if (direccionId != null && tipoEntrega == 'DELIVERY') {
        debugPrint('   Dirección ID: $direccionId');
      }
      if (horaInicio != null) {
        debugPrint(
          '   Hora inicio: ${horaInicio.hour}:${horaInicio.minute.toString().padLeft(2, '0')}',
        );
      }
      if (horaFin != null) {
        debugPrint(
          '   Hora fin: ${horaFin.hour}:${horaFin.minute.toString().padLeft(2, '0')}',
        );
      }
      debugPrint('   Cuerpo de la petición: ${requestBody.toString()}');

      final response = await _apiService.post('/proformas', data: requestBody);

      // Backend wraps proforma data inside data.proforma
      final apiResponse = ApiResponse<Pedido>.fromJson(response.data, (data) {
        // Extract proforma from nested structure if present
        final proformaData =
            data is Map<String, dynamic> && data.containsKey('proforma')
            ? data['proforma'] as Map<String, dynamic>
            : data as Map<String, dynamic>;
        return Pedido.fromJson(proformaData);
      });

      return apiResponse..additionalData = _faltantes(response.data);
    } on DioException catch (e) {
      return ApiResponse<Pedido>(
        success: false,
        message: _getErrorMessage(e),
        data: null,
        additionalData: _faltantes(e.response?.data),
      );
    } catch (e) {
      return ApiResponse<Pedido>(
        success: false,
        message: 'Error inesperado al crear pedido: ${e.toString()}',
        data: null,
      );
    }
  }

  /// ✅ NUEVO: Actualizar una proforma existente (para edición)
  ///
  /// Parámetros:
  /// - proformaId: ID de la proforma a actualizar
  /// - clienteId: ID del cliente
  /// - items: Lista de items actualizados con formato {producto_id, cantidad, precio_unitario}
  /// - tipoEntrega: Tipo de entrega (DELIVERY o PICKUP)
  /// - fechaProgramada: Fecha programada de entrega
  /// - direccionId: ID de la dirección de entrega (REQUERIDO para DELIVERY, NULL para PICKUP)
  /// - horaInicio: Hora de inicio preferida (opcional)
  /// - horaFin: Hora de fin preferida (opcional)
  /// - observaciones: Observaciones adicionales (opcional)
  /// - politicaPago: Política de pago seleccionada
  Future<ApiResponse<Pedido>> actualizarProforma({
    required int proformaId,
    required int clienteId,
    required List<Map<String, dynamic>> items,
    required String tipoEntrega,
    required DateTime fechaProgramada,
    int? direccionId,
    TimeOfDay? horaInicio,
    TimeOfDay? horaFin,
    String? observaciones,
    String politicaPago = 'CONTRA_ENTREGA',
  }) async {
    try {
      // Preparar el cuerpo de la petición
      final Map<String, dynamic> requestBody = {
        'cliente_id': clienteId,
        'productos': items,
        'tipo_entrega': tipoEntrega,
        'fecha_programada': fechaProgramada.toIso8601String(),
        'requiere_envio':
            tipoEntrega == 'DELIVERY', // ✅ Nuevo: indica si requiere envío
      };

      // Agregar dirección SOLO si es DELIVERY
      if (tipoEntrega == 'DELIVERY' && direccionId != null) {
        requestBody['direccion_entrega_solicitada_id'] = direccionId;
      }

      // Agregar campos opcionales si están presentes
      if (horaInicio != null) {
        requestBody['hora_inicio_preferida'] =
            '${horaInicio.hour.toString().padLeft(2, '0')}:${horaInicio.minute.toString().padLeft(2, '0')}';
      }

      if (horaFin != null) {
        requestBody['hora_fin_preferida'] =
            '${horaFin.hour.toString().padLeft(2, '0')}:${horaFin.minute.toString().padLeft(2, '0')}';
      }

      if (observaciones != null && observaciones.isNotEmpty) {
        requestBody['observaciones'] = observaciones;
      }

      requestBody['politica_pago'] = politicaPago;

      debugPrint(
        '📝 Actualizando proforma #$proformaId con ${items.length} productos',
      );
      debugPrint('   Cliente ID: $clienteId');
      debugPrint('   Tipo de entrega: $tipoEntrega');
      debugPrint('   Requiere envío: ${tipoEntrega == 'DELIVERY'}');
      debugPrint('   Fecha programada: ${fechaProgramada.toIso8601String()}');
      if (direccionId != null && tipoEntrega == 'DELIVERY') {
        debugPrint('   Dirección ID: $direccionId');
      }
      debugPrint('   Política de pago: $politicaPago');

      final response = await _apiService.put(
        '/proformas/$proformaId',
        data: requestBody,
      );

      // Backend wraps proforma data inside data.proforma
      final apiResponse = ApiResponse<Pedido>.fromJson(response.data, (data) {
        // Extract proforma from nested structure if present
        final proformaData =
            data is Map<String, dynamic> && data.containsKey('proforma')
            ? data['proforma'] as Map<String, dynamic>
            : data as Map<String, dynamic>;
        return Pedido.fromJson(proformaData);
      });

      return apiResponse..additionalData = _faltantes(response.data);
    } on DioException catch (e) {
      return ApiResponse<Pedido>(
        success: false,
        message: _getErrorMessage(e),
        data: null,
        additionalData: _faltantes(e.response?.data),
      );
    } catch (e) {
      return ApiResponse<Pedido>(
        success: false,
        message: 'Error inesperado al actualizar proforma: ${e.toString()}',
        data: null,
      );
    }
  }

  /// Productos que no alcanzan, si el servidor los detalla en el error.
  Map<String, dynamic>? _faltantes(dynamic cuerpo) {
    final productos = cuerpo is Map ? cuerpo['productos_sin_stock'] : null;
    return productos == null ? null : {'productos_sin_stock': productos};
  }

  /// Obtener historial de pedidos del cliente autenticado
  ///
  /// Parámetros:
  /// - page: Número de página (default: 1)
  /// - perPage: Items por página (default: 15)
  /// - estado: Filtrar por estado (opcional)
  /// - fechaDesde: Filtrar desde fecha de creación (opcional)
  /// - fechaHasta: Filtrar hasta fecha de creación (opcional)
  /// - cliente: Buscar por nombre, teléfono o NIT del cliente (opcional)
  /// - ✅ NUEVO: fechaVencimientoDesde/Hasta: Filtrar por fecha de vencimiento
  /// - ✅ NUEVO: fechaEntregaSolicitadaDesde/Hasta: Filtrar por fecha de entrega solicitada
  Future<PaginatedResponse<Pedido>> getPedidosCliente({
    int page = 1,
    int perPage = 15,
    String? estado,
    DateTime? fechaDesde,
    DateTime? fechaHasta,
    String? search,
    DateTime? fechaVencimientoDesde,
    DateTime? fechaVencimientoHasta,
    DateTime? fechaEntregaSolicitadaDesde,
    DateTime? fechaEntregaSolicitadaHasta,
    int? preventistaId,
    int? creadorId,
  }) async {
    try {
      final queryParams = <String, dynamic>{'page': page, 'per_page': perPage};

      if (preventistaId != null) queryParams['preventista_id'] = preventistaId;
      if (creadorId == creadorCliente) {
        queryParams['creado_por_cliente'] = 1;
      } else if (creadorId != null) {
        queryParams['usuario_creador_id'] = creadorId;
      }

      if (estado != null) {
        // El cliente filtra por etapa del recorrido; el personal, por estado
        queryParams[EtapaPedido.es(estado) ? 'etapa' : 'estado'] = estado;
      }

      // ✅ ACTUALIZADO: Solo agregar fechas si el usuario las proporciona explícitamente
      if (fechaDesde != null) {
        queryParams['fecha_desde'] = _formatearFecha(fechaDesde);
      }

      if (fechaHasta != null) {
        queryParams['fecha_hasta'] = _formatearFecha(fechaHasta);
      }

      // ✅ ACTUALIZADO: Cambiar de 'cliente' a 'search' para búsqueda unificada
      if (search != null && search.isNotEmpty) {
        queryParams['search'] = search;
      }

      // ✅ NUEVO: Agregar filtros de fechas específicas
      if (fechaVencimientoDesde != null) {
        queryParams['fecha_vencimiento_desde'] = _formatearFecha(
          fechaVencimientoDesde,
        );
      }

      if (fechaVencimientoHasta != null) {
        // El servidor excluye este día (los otros 'hasta' sí lo incluyen)
        queryParams['fecha_vencimiento_hasta'] = _formatearFecha(
          fechaVencimientoHasta.add(const Duration(days: 1)),
        );
      }

      if (fechaEntregaSolicitadaDesde != null) {
        queryParams['fecha_entrega_solicitada_desde'] = _formatearFecha(
          fechaEntregaSolicitadaDesde,
        );
      }

      if (fechaEntregaSolicitadaHasta != null) {
        queryParams['fecha_entrega_solicitada_hasta'] = _formatearFecha(
          fechaEntregaSolicitadaHasta,
        );
      }

      final response = await _apiService.get(
        '/proformas',
        queryParameters: queryParams,
      );

      return PaginatedResponse<Pedido>.fromJson(
        response.data,
        (json) => Pedido.fromJson(json),
      );
    } on DioException catch (e) {
      return PaginatedResponse<Pedido>(
        success: false,
        message: _getErrorMessage(e),
        data: null,
      );
    } catch (e) {
      return PaginatedResponse<Pedido>(
        success: false,
        message: 'Error inesperado al obtener pedidos: ${e.toString()}',
        data: null,
      );
    }
  }

  /// Los pedidos de un cliente que se entregan de hoy en adelante o debían
  /// entregarse en los últimos 7 días, en cualquier estado. Más atrás hay
  /// cientos ya entregados que nadie cerró.
  /// Vacío si no tiene o no se pudieron traer.
  Future<List<Pedido>> getPedidosPorRecibir(int clienteId) async {
    final hoy = DateTime.now();
    try {
      final response = await _apiService.get(
        '/proformas',
        queryParameters: {
          'cliente_id': clienteId,
          'fecha_entrega_solicitada_desde': _formatearFecha(
            DateTime(hoy.year, hoy.month, hoy.day - 7),
          ),
          'per_page': 50,
        },
      );
      return PaginatedResponse<Pedido>.fromJson(
            response.data,
            (json) => Pedido.fromJson(json),
          ).data?.data ??
          const [];
    } catch (e) {
      debugPrint('No se pudieron traer los pedidos previos: $e');
      return const [];
    }
  }

  /// Obtener detalle completo de un pedido
  ///
  /// Incluye: cliente, dirección, items, historial de estados, reservas
  Future<ApiResponse<Pedido>> getPedido(int id) async {
    try {
      final response = await _apiService.get('/proformas/$id');

      final apiResponse = ApiResponse<Pedido>.fromJson(
        response.data,
        (data) => Pedido.fromJson(data),
      );

      return apiResponse;
    } on DioException catch (e) {
      return ApiResponse<Pedido>(
        success: false,
        message: _getErrorMessage(e),
        data: null,
      );
    } catch (e) {
      return ApiResponse<Pedido>(
        success: false,
        message: 'Error inesperado al obtener pedido: ${e.toString()}',
        data: null,
      );
    }
  }

  /// Consultar solo el estado actual del pedido (lightweight)
  ///
  /// Útil para polling o actualizaciones rápidas sin cargar toda la data
  Future<ApiResponse<Map<String, dynamic>>> getEstadoPedido(int id) async {
    try {
      final response = await _apiService.get('/proformas/$id/estado');

      return ApiResponse<Map<String, dynamic>>.fromJson(
        response.data,
        (data) => data,
      );
    } on DioException catch (e) {
      return ApiResponse<Map<String, dynamic>>(
        success: false,
        message: _getErrorMessage(e),
        data: null,
      );
    } catch (e) {
      return ApiResponse<Map<String, dynamic>>(
        success: false,
        message: 'Error inesperado al obtener estado: ${e.toString()}',
        data: null,
      );
    }
  }

  /// Extender las reservas de stock de un pedido
  ///
  /// Útil cuando el cliente necesita más tiempo antes de que expire la reserva
  Future<ApiResponse<void>> extenderReservas(int pedidoId) async {
    try {
      final response = await _apiService.post(
        '/proformas/$pedidoId/extender-reservas',
      );

      return ApiResponse<void>.fromJson(response.data, (data) => null);
    } on DioException catch (e) {
      return ApiResponse<void>(
        success: false,
        message: _getErrorMessage(e),
        data: null,
      );
    } catch (e) {
      return ApiResponse<void>(
        success: false,
        message: 'Error inesperado al extender reservas: ${e.toString()}',
        data: null,
      );
    }
  }

  /// Verificar disponibilidad de stock antes de crear pedido
  Future<ApiResponse<Map<String, dynamic>>> verificarStock(
    List<Map<String, dynamic>> items,
  ) async {
    try {
      final response = await _apiService.post(
        '/proformas/verificar-stock',
        data: {'items': items},
      );

      return ApiResponse<Map<String, dynamic>>.fromJson(
        response.data,
        (data) => data,
      );
    } on DioException catch (e) {
      return ApiResponse<Map<String, dynamic>>(
        success: false,
        message: _getErrorMessage(e),
        data: null,
      );
    } catch (e) {
      return ApiResponse<Map<String, dynamic>>(
        success: false,
        message: 'Error inesperado al verificar stock: ${e.toString()}',
        data: null,
      );
    }
  }

  // Helper para extraer mensaje de error de DioException
  String _getErrorMessage(DioException e) {
    if (e.response != null) {
      // El servidor respondió con un error
      final data = e.response!.data;

      if (data is Map<String, dynamic>) {
        // Intentar extraer el mensaje del response
        if (data.containsKey('message')) {
          return data['message'] as String;
        } else if (data.containsKey('error')) {
          return data['error'] as String;
        } else if (data.containsKey('errors')) {
          // Validaciones de Laravel
          final errors = data['errors'] as Map<String, dynamic>;
          final firstError = errors.values.first;
          if (firstError is List && firstError.isNotEmpty) {
            return firstError.first as String;
          }
          return 'Error de validación';
        }
      }

      return 'Error del servidor: ${e.response!.statusCode}';
    } else if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      return 'Tiempo de espera agotado. Verifica tu conexión.';
    } else if (e.type == DioExceptionType.connectionError) {
      return 'No se pudo conectar al servidor. Verifica tu conexión.';
    } else {
      return 'Error de red: ${e.message}';
    }
  }

  /// ✅ Helper para formatear DateTime a string en formato YYYY-MM-DD
  /// Convierte DateTime a formato de fecha solo (sin hora)
  String _formatearFecha(DateTime fecha) {
    return '${fecha.year}-${fecha.month.toString().padLeft(2, '0')}-${fecha.day.toString().padLeft(2, '0')}';
  }
}
