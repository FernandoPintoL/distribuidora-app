import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../models/models.dart';
import '../models/precio_rango.dart';
import 'api_service.dart';

class ProductService {
  final ApiService _apiService = ApiService();

  /// Obtiene lista de productos disponibles para venta
  ///
  /// ✅ IMPORTANTE: El almacén se obtiene AUTOMÁTICAMENTE del servidor
  /// NO enviar 'almacen_id' en el request
  ///
  /// ✅ ACTUALIZADO: El backend (indexApi) ahora incluye COMBOS como buscarApi
  /// - Trae: es_combo, combo_items, combo_grupos, capacidad
  /// - Mantiene paginación y filtros del listado
  ///
  /// El servidor valida que:
  /// 1. Usuario tenga rol permitido (Preventista, Cliente, Chofer, Super Admin)
  /// 2. Usuario tenga empresa asignada
  /// 3. Empresa tenga almacén de venta asignado
  /// 4. Solo lista productos con:
  ///    - Stock disponible > 0 en el almacén de la empresa
  ///    - Precio de venta válido (tipo_precio_id = 2, precio > 0)
  ///    - Producto activo
  Future<PaginatedResponse<Producto>> getProducts({
    int page = 1,
    int perPage = 20,
    String? search,
    int? categoryId,
    int? brandId,
    int? supplierId,
    bool? active,
  }) async {
    try {
      final queryParams = <String, dynamic>{'page': page, 'per_page': perPage};

      // ✅ Parámetros opcionales de búsqueda y filtro
      if (search != null && search.isNotEmpty) {
        queryParams['q'] = search;
      }
      if (categoryId != null) {
        queryParams['categoria_id'] = categoryId;
      }
      if (brandId != null) {
        queryParams['marca_id'] = brandId;
      }
      if (supplierId != null) {
        queryParams['proveedor_id'] = supplierId;
      }
      if (active != null) {
        queryParams['activo'] = active;
      }

      final response = await _apiService.get(
        '/productos',
        queryParameters: queryParams,
      );

      return PaginatedResponse<Producto>.fromJson(
        response.data,
        (json) => Producto.fromJson(json),
      );
    } on DioException catch (e) {
      return PaginatedResponse<Producto>(
        success: false,
        message: _getErrorMessage(e),
        data: null,
      );
    } catch (e) {
      return PaginatedResponse<Producto>(
        success: false,
        message: 'Error inesperado: ${e.toString()}',
        data: null,
      );
    }
  }

  Future<ApiResponse<List<Producto>>> searchProducts(
    String query, {
    int limit = 10,
  }) async {
    try {
      final response = await _apiService.get(
        '/productos/buscar',
        queryParameters: {'q': query, 'limite': limit},
      );

      final apiResponse = ApiResponse<List<Producto>>.fromJson(
        response.data,
        (data) =>
            (data as List).map((item) => Producto.fromJson(item)).toList(),
      );

      return apiResponse;
    } on DioException catch (e) {
      return ApiResponse<List<Producto>>(
        success: false,
        message: _getErrorMessage(e),
        data: null,
      );
    } catch (e) {
      return ApiResponse<List<Producto>>(
        success: false,
        message: 'Error inesperado: ${e.toString()}',
        data: null,
      );
    }
  }

  Future<ApiResponse<Producto>> getProduct(int id) async {
    try {
      final response = await _apiService.get('/productos/$id');

      return ApiResponse<Producto>.fromJson(
        response.data,
        (data) => Producto.fromJson(data),
      );
    } on DioException catch (e) {
      return ApiResponse<Producto>(
        success: false,
        message: _getErrorMessage(e),
        data: null,
      );
    } catch (e) {
      return ApiResponse<Producto>(
        success: false,
        message: 'Error inesperado: ${e.toString()}',
        data: null,
      );
    }
  }

  /// Precios por cantidad del producto, de menor a mayor cantidad. Si no tiene
  /// o no se pueden cargar devuelve una lista vacía: son un dato adicional.
  Future<List<PrecioRango>> getRangosPrecio(int productoId) async {
    try {
      final response = await _apiService.get(
        '/productos/$productoId/rangos-precio',
      );
      final datos = response.data is Map ? response.data['data'] : null;
      if (datos is! List) return const [];
      return [
        for (final d in datos)
          if (d is Map) ?PrecioRango.desdeJson(Map<String, dynamic>.from(d)),
      ]..sort((a, b) => a.minima.compareTo(b.minima));
    } catch (e) {
      debugPrint('❌ Error al cargar los rangos de precio: $e');
      return const [];
    }
  }

  Future<ApiResponse<Producto>> createProduct({
    required String nombre,
    required String codigo,
    String? descripcion,
    int? categoriaId,
    int? marcaId,
    int? proveedorId,
    int? unidadMedidaId,
    double? precioCompra,
    double? precioVenta,
    int? stockMinimo,
    int? stockMaximo,
    bool activo = true,
  }) async {
    try {
      final data = {
        'nombre': nombre,
        'codigo': codigo,
        'descripcion': descripcion,
        'categoria_id': categoriaId,
        'marca_id': marcaId,
        'proveedor_id': proveedorId,
        'unidad_medida_id': unidadMedidaId,
        'precio_compra': precioCompra,
        'precio_venta': precioVenta,
        'stock_minimo': stockMinimo,
        'stock_maximo': stockMaximo,
        'activo': activo,
      };

      final response = await _apiService.post('/productos', data: data);

      return ApiResponse<Producto>.fromJson(
        response.data,
        (data) => Producto.fromJson(data),
      );
    } on DioException catch (e) {
      return ApiResponse<Producto>(
        success: false,
        message: _getErrorMessage(e),
        data: null,
      );
    } catch (e) {
      return ApiResponse<Producto>(
        success: false,
        message: 'Error inesperado: ${e.toString()}',
        data: null,
      );
    }
  }

  Future<ApiResponse<Producto>> updateProduct(
    int id, {
    String? nombre,
    String? codigo,
    String? descripcion,
    int? categoriaId,
    int? marcaId,
    int? proveedorId,
    int? unidadMedidaId,
    double? precioCompra,
    double? precioVenta,
    int? stockMinimo,
    int? stockMaximo,
    bool? activo,
  }) async {
    try {
      final data = <String, dynamic>{};

      if (nombre != null) data['nombre'] = nombre;
      if (codigo != null) data['codigo'] = codigo;
      if (descripcion != null) data['descripcion'] = descripcion;
      if (categoriaId != null) data['categoria_id'] = categoriaId;
      if (marcaId != null) data['marca_id'] = marcaId;
      if (proveedorId != null) data['proveedor_id'] = proveedorId;
      if (unidadMedidaId != null) data['unidad_medida_id'] = unidadMedidaId;
      if (precioCompra != null) data['precio_compra'] = precioCompra;
      if (precioVenta != null) data['precio_venta'] = precioVenta;
      if (stockMinimo != null) data['stock_minimo'] = stockMinimo;
      if (stockMaximo != null) data['stock_maximo'] = stockMaximo;
      if (activo != null) data['activo'] = activo;

      final response = await _apiService.put('/productos/$id', data: data);

      return ApiResponse<Producto>.fromJson(
        response.data,
        (data) => Producto.fromJson(data),
      );
    } on DioException catch (e) {
      return ApiResponse<Producto>(
        success: false,
        message: _getErrorMessage(e),
        data: null,
      );
    } catch (e) {
      return ApiResponse<Producto>(
        success: false,
        message: 'Error inesperado: ${e.toString()}',
        data: null,
      );
    }
  }

  Future<ApiResponse<Null>> deleteProduct(int id) async {
    try {
      final response = await _apiService.delete('/productos/$id');

      return ApiResponse<Null>.fromJson(response.data);
    } on DioException catch (e) {
      return ApiResponse<Null>(
        success: false,
        message: _getErrorMessage(e),
        data: null,
      );
    } catch (e) {
      return ApiResponse<Null>(
        success: false,
        message: 'Error inesperado: ${e.toString()}',
        data: null,
      );
    }
  }

  String _getErrorMessage(DioException e) {
    if (e.response?.data != null) {
      try {
        final errorData = e.response!.data;
        if (errorData is Map<String, dynamic>) {
          if (errorData.containsKey('message')) {
            return errorData['message'];
          }
          if (errorData.containsKey('error')) {
            return errorData['error'];
          }
        }
      } catch (_) {}
    }

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
        return 'Tiempo de conexión agotado';
      case DioExceptionType.sendTimeout:
        return 'Tiempo de envío agotado';
      case DioExceptionType.receiveTimeout:
        return 'Tiempo de recepción agotado';
      case DioExceptionType.badResponse:
        return 'Error del servidor: ${e.response?.statusCode}';
      case DioExceptionType.cancel:
        return 'Solicitud cancelada';
      default:
        return 'Error de conexión';
    }
  }
}
