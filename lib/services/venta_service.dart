import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../models/models.dart';
import 'api_service.dart';
import 'pedido_service.dart'
    show PersonasParaFiltrar, leerPersonasParaFiltrar;

/// Servicio para gestionar ventas (órdenes confirmadas)
///
/// Una venta es una proforma que ha sido confirmada y convertida,
/// con información completa de pagos, logística y seguimiento.
class VentaService {
  final ApiService _apiService = ApiService();

  /// Obtener una venta por su ID
  ///
  /// Parámetros:
  /// - ventaId: ID de la venta a obtener
  ///
  /// Retorna:
  /// - Success: Datos completos de la venta con estado logístico y pago
  /// - Error: Mensaje de error descriptivo
  Future<ApiResponse<Venta>> getVenta(int ventaId) async {
    try {
      debugPrint('📦 Obteniendo venta #$ventaId');

      // ✅ CORREGIDO: Usar ruta correcta /ventas/{id} (no /app/ventas)
      final response = await _apiService.get('/ventas/$ventaId');

      final Map<String, dynamic> responseData =
          response.data as Map<String, dynamic>;

      if (responseData['success'] == true && responseData['data'] != null) {
        final venta = Venta.fromJson(
          responseData['data'] as Map<String, dynamic>,
        );

        return ApiResponse<Venta>(
          success: true,
          message:
              responseData['message'] as String? ??
              'Venta obtenida exitosamente',
          data: venta,
        );
      } else {
        return ApiResponse<Venta>(
          success: false,
          message:
              responseData['message'] as String? ?? 'Error al obtener venta',
          data: null,
        );
      }
    } on DioException catch (e) {
      return ApiResponse<Venta>(
        success: false,
        message: _getErrorMessage(e),
        data: null,
      );
    } catch (e) {
      return ApiResponse<Venta>(
        success: false,
        message: 'Error inesperado al obtener venta: ${e.toString()}',
        data: null,
      );
    }
  }

  /// Obtener una venta por ID de proforma
  ///
  /// Parámetros:
  /// - proformaId: ID de la proforma (que fue convertida a venta)
  ///
  /// Retorna:
  /// - Success: Venta asociada a la proforma
  /// - Error: Mensaje de error descriptivo
  Future<ApiResponse<Venta>> getVentaByProformaId(int proformaId) async {
    try {
      debugPrint('📦 Obteniendo venta para proforma #$proformaId');

      final response = await _apiService.get(
        '/ventas',
        queryParameters: {'proforma_id': proformaId},
      );

      final Map<String, dynamic> responseData =
          response.data as Map<String, dynamic>;

      if (responseData['success'] == true && responseData['data'] != null) {
        // Backend retorna lista, tomar el primero
        final dataList = responseData['data'] as List<dynamic>?;
        if (dataList != null && dataList.isNotEmpty) {
          final venta = Venta.fromJson(dataList.first as Map<String, dynamic>);
          return ApiResponse<Venta>(
            success: true,
            message:
                responseData['message'] as String? ??
                'Venta obtenida exitosamente',
            data: venta,
          );
        } else {
          return ApiResponse<Venta>(
            success: false,
            message: 'No se encontró venta para esta proforma',
            data: null,
          );
        }
      } else {
        return ApiResponse<Venta>(
          success: false,
          message:
              responseData['message'] as String? ?? 'Error al obtener venta',
          data: null,
        );
      }
    } on DioException catch (e) {
      return ApiResponse<Venta>(
        success: false,
        message: _getErrorMessage(e),
        data: null,
      );
    } catch (e) {
      return ApiResponse<Venta>(
        success: false,
        message: 'Error inesperado al obtener venta: ${e.toString()}',
        data: null,
      );
    }
  }

  /// Obtener estado de pago detallado de una venta
  ///
  /// Parámetros:
  /// - ventaId: ID de la venta
  ///
  /// Retorna:
  /// - Success: Mapa con información de pago (estado, monto_pagado, monto_pendiente, etc.)
  /// - Error: Mensaje de error descriptivo
  Future<ApiResponse<Map<String, dynamic>>> getEstadoPago(int ventaId) async {
    try {
      debugPrint('💳 Obteniendo estado de pago para venta #$ventaId');

      final response = await _apiService.get(
        '/app/ventas/$ventaId/estado-pago',
      );

      final Map<String, dynamic> responseData =
          response.data as Map<String, dynamic>;

      if (responseData['success'] == true && responseData['data'] != null) {
        return ApiResponse<Map<String, dynamic>>(
          success: true,
          message:
              responseData['message'] as String? ??
              'Estado de pago obtenido exitosamente',
          data: responseData['data'] as Map<String, dynamic>,
        );
      } else {
        return ApiResponse<Map<String, dynamic>>(
          success: false,
          message:
              responseData['message'] as String? ??
              'Error al obtener estado de pago',
          data: null,
        );
      }
    } on DioException catch (e) {
      return ApiResponse<Map<String, dynamic>>(
        success: false,
        message: _getErrorMessage(e),
        data: null,
      );
    } catch (e) {
      return ApiResponse<Map<String, dynamic>>(
        success: false,
        message: 'Error inesperado al obtener estado de pago: ${e.toString()}',
        data: null,
      );
    }
  }

  /// Registrar un pago para una venta
  ///
  /// Parámetros:
  /// - ventaId: ID de la venta
  /// - monto: Monto pagado
  /// - tipoPago: Tipo de pago (EFECTIVO, TRANSFERENCIA, QR, TARJETA, etc.)
  /// - numeroReferencia: Número de referencia opcional (para transferencias, cheques, etc.)
  /// - observaciones: Notas adicionales del pago
  ///
  /// Retorna:
  /// - Success: Datos de la venta actualizada
  /// - Error: Mensaje de error descriptivo
  Future<ApiResponse<Map<String, dynamic>>> registrarPago({
    required int ventaId,
    required double monto,
    required String tipoPago,
    String? numeroReferencia,
    String? observaciones,
  }) async {
    try {
      debugPrint(
        '💰 Registrando pago para venta #$ventaId: Bs. $monto ($tipoPago)',
      );

      final response = await _apiService.post(
        '/app/ventas/$ventaId/pagos',
        data: {
          'monto': monto,
          'tipo_pago': tipoPago,
          if (numeroReferencia != null) 'numero_referencia': numeroReferencia,
          if (observaciones != null) 'observaciones': observaciones,
        },
      );

      final Map<String, dynamic> responseData =
          response.data as Map<String, dynamic>;

      if (responseData['success'] == true) {
        return ApiResponse<Map<String, dynamic>>(
          success: true,
          message:
              responseData['message'] as String? ??
              'Pago registrado exitosamente',
          data: responseData['data'] as Map<String, dynamic>?,
        );
      } else {
        return ApiResponse<Map<String, dynamic>>(
          success: false,
          message:
              responseData['message'] as String? ?? 'Error al registrar pago',
          data: null,
        );
      }
    } on DioException catch (e) {
      return ApiResponse<Map<String, dynamic>>(
        success: false,
        message: _getErrorMessage(e),
        data: null,
      );
    } catch (e) {
      return ApiResponse<Map<String, dynamic>>(
        success: false,
        message: 'Error inesperado al registrar pago: ${e.toString()}',
        data: null,
      );
    }
  }

  /// Una página de ventas, la última primero. A un cliente el servidor le da
  /// solo las suyas. Sin fechas, las de siempre.
  Future<ApiResponse<PaginaVentas>> getVentas({
    int pagina = 1,
    String? estadoPago,
    String busqueda = '',
    DateTime? desde,
    DateTime? hasta,
    int? preventistaId,
    int? creadorId,
    String? etapa,
  }) async {
    try {
      final response = await _apiService.get(
        '/ventas',
        queryParameters: {
          'page': pagina,
          'per_page': 20,
          'estado_pago': ?estadoPago,
          if (busqueda.isNotEmpty) 'busqueda': busqueda,
          'preventista_id': ?preventistaId,
          'usuario_id': ?creadorId,
          'etapa': ?etapa,
          // Solo el día: con la hora el servidor falla
          'fecha_desde': ?desde?.toIso8601String().split('T').first,
          'fecha_hasta': ?hasta?.toIso8601String().split('T').first,
          // Si no se le pide, sin filtros devuelve únicamente las de hoy
          if (desde == null && hasta == null) 'todas_fechas': 1,
        },
      );
      final datos = response.data as Map<String, dynamic>;
      if (datos['success'] == true) {
        return ApiResponse(
          success: true,
          message: '',
          data: (
            ventas: [
              for (final venta in datos['data'] as List) Venta.fromJson(venta),
            ],
            total: datos['total'] as int,
            hayMas: datos['has_more_pages'] == true,
            porEtapa: datos['por_etapa'] as Map<String, dynamic>?,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error al obtener las ventas: $e');
    }
    return ApiResponse(
      success: false,
      message: 'Revisa tu conexión e intenta de nuevo',
    );
  }

  /// Preventistas y quienes registraron ventas, para filtrar. null si falló.
  Future<PersonasParaFiltrar?> getPersonasFiltro() async {
    try {
      final response = await _apiService.get('/ventas/filtros/personas');
      return leerPersonasParaFiltrar(response.statusCode, response.data);
    } catch (e) {
      debugPrint('⚠️ No se pudieron cargar las personas para filtrar: $e');
      return null;
    }
  }

  /// Helper para obtener mensaje de error desde DioException
  String _getErrorMessage(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
        return 'Tiempo de conexión agotado';
      case DioExceptionType.sendTimeout:
        return 'Tiempo de envío agotado';
      case DioExceptionType.receiveTimeout:
        return 'Tiempo de recepción agotado';
      case DioExceptionType.badResponse:
        return e.response?.data?['message'] ?? 'Error del servidor';
      case DioExceptionType.cancel:
        return 'Solicitud cancelada';
      case DioExceptionType.connectionError:
        return 'Error de conexión';
      case DioExceptionType.unknown:
        return 'Error desconocido: ${e.message}';
      default:
        return 'Error inesperado';
    }
  }
}
