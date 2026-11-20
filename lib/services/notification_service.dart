import 'package:flutter/foundation.dart';
import '../models/models.dart';
import 'api_service.dart';

/// Servicio para gestionar notificaciones persistentes desde Laravel
class NotificationService {
  final ApiService _apiService = ApiService();

  /// Bandeja: notificaciones de HOY + no leídas anteriores, con textos del servidor.
  Future<BandejaNotificaciones> getBandeja({int limit = 50}) async {
    try {
      final response = await _apiService.get(
        '/mis-notificaciones/bandeja',
        queryParameters: {'limit': limit},
      );

      if (response.statusCode == 200 && response.data['success'] == true) {
        final List data = response.data['data'] as List;
        final meta = (response.data['meta'] as Map?)?.cast<String, dynamic>() ?? {};
        return BandejaNotificaciones(
          items: data.map((n) => AppNotification.fromJson(n as Map<String, dynamic>)).toList(),
          noLeidas: (meta['no_leidas'] as num?)?.toInt() ?? 0,
          porCategoria: ((meta['por_categoria'] as Map?) ?? {})
              .map((k, v) => MapEntry('$k', (v as num).toInt())),
        );
      }

      throw Exception('Error al obtener la bandeja de notificaciones');
    } catch (e) {
      debugPrint('❌ Error en getBandeja: $e');
      rethrow;
    }
  }

  /// Historial paginado. [categoria]: proformas | entregas | creditos | avisos.
  /// [estado]: todas | leidas | no_leidas.
  Future<HistorialNotificaciones> getHistorial({
    String? categoria,
    String estado = 'todas',
    int page = 1,
    int perPage = 25,
  }) async {
    try {
      final response = await _apiService.get(
        '/mis-notificaciones/historial',
        queryParameters: {
          if (categoria != null) 'categoria': categoria,
          'estado': estado,
          'page': page,
          'per_page': perPage,
        },
      );

      if (response.statusCode == 200 && response.data['success'] == true) {
        final List data = response.data['data'] as List;
        final meta = (response.data['meta'] as Map?)?.cast<String, dynamic>() ?? {};
        return HistorialNotificaciones(
          items: data.map((n) => AppNotification.fromJson(n as Map<String, dynamic>)).toList(),
          paginaActual: (meta['current_page'] as num?)?.toInt() ?? page,
          ultimaPagina: (meta['last_page'] as num?)?.toInt() ?? page,
          total: (meta['total'] as num?)?.toInt() ?? 0,
        );
      }

      throw Exception('Error al obtener el historial de notificaciones');
    } catch (e) {
      debugPrint('❌ Error en getHistorial: $e');
      rethrow;
    }
  }

  /// Marcar notificación como leída
  Future<bool> markAsRead(int notificationId) async {
    try {
      final response = await _apiService.post(
        '/mis-notificaciones/$notificationId/marcar-leida',
      );

      return response.statusCode == 200 && response.data['success'] == true;
    } catch (e) {
      debugPrint('❌ Error en markAsRead: $e');
      return false;
    }
  }

  /// Marcar notificación como no leída
  Future<bool> markAsUnread(int notificationId) async {
    try {
      final response = await _apiService.post(
        '/mis-notificaciones/$notificationId/marcar-no-leida',
      );

      return response.statusCode == 200 && response.data['success'] == true;
    } catch (e) {
      debugPrint('❌ Error en markAsUnread: $e');
      return false;
    }
  }

  /// Marcar todas las notificaciones como leídas
  Future<bool> markAllAsRead() async {
    try {
      final response = await _apiService.post(
        '/mis-notificaciones/marcar-todas-leidas',
      );

      return response.statusCode == 200 && response.data['success'] == true;
    } catch (e) {
      debugPrint('❌ Error en markAllAsRead: $e');
      return false;
    }
  }

  /// Obtener estadísticas de notificaciones
  Future<NotificationStats?> getStats() async {
    try {
      final response = await _apiService.get('/mis-notificaciones/estadisticas');

      if (response.statusCode == 200 && response.data['success'] == true) {
        return NotificationStats.fromJson(response.data['data'] as Map<String, dynamic>);
      }

      return null;
    } catch (e) {
      debugPrint('❌ Error en getStats: $e');
      return null;
    }
  }

  /// Eliminar una notificación
  Future<bool> deleteNotification(int notificationId) async {
    try {
      final response = await _apiService.delete(
        '/mis-notificaciones/$notificationId',
      );

      return response.statusCode == 200 && response.data['success'] == true;
    } catch (e) {
      debugPrint('❌ Error en deleteNotification: $e');
      return false;
    }
  }

  /// Eliminar todas las notificaciones del usuario
  Future<bool> deleteAllNotifications() async {
    try {
      final response = await _apiService.delete(
        '/mis-notificaciones/eliminar-todas',
      );

      return response.statusCode == 200 && response.data['success'] == true;
    } catch (e) {
      debugPrint('❌ Error en deleteAllNotifications: $e');
      return false;
    }
  }
}

/// Resultado de la bandeja.
class BandejaNotificaciones {
  final List<AppNotification> items;
  final int noLeidas;
  final Map<String, int> porCategoria;

  const BandejaNotificaciones({
    required this.items,
    required this.noLeidas,
    required this.porCategoria,
  });
}

/// Página del historial.
class HistorialNotificaciones {
  final List<AppNotification> items;
  final int paginaActual;
  final int ultimaPagina;
  final int total;

  const HistorialNotificaciones({
    required this.items,
    required this.paginaActual,
    required this.ultimaPagina,
    required this.total,
  });

  bool get hayMas => paginaActual < ultimaPagina;
}
