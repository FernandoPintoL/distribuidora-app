import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/models.dart';
import '../services/services.dart';

/// Estado de la pantalla de notificaciones.
///
/// Usa la misma bandeja que la campana de la web: notificaciones de HOY +
/// no leídas anteriores, con título y mensaje armados por el servidor.
class NotificationProvider with ChangeNotifier {
  final NotificationService _service = NotificationService();

  List<AppNotification> _notifications = [];
  NotificationStats? _stats;
  Map<String, int> _porCategoria = {};
  bool _isLoading = false;
  String? _error;

  // Getters
  List<AppNotification> get notifications => _notifications;
  NotificationStats? get stats => _stats;
  bool get isLoading => _isLoading;
  String? get error => _error;
  int get unreadCount => _stats?.unread ?? 0;

  /// No leídas por categoría (proformas, entregas, creditos, avisos).
  Map<String, int> get noLeidasPorCategoria => _porCategoria;

  /// Cargar la bandeja (hoy + no leídas).
  Future<void> loadBandeja() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final bandeja = await _service.getBandeja();
      _notifications = bandeja.items;
      _porCategoria = bandeja.porCategoria;
      _stats = NotificationStats(
        total: _stats?.total ?? bandeja.items.length,
        unread: bandeja.noLeidas,
        read: _stats?.read ?? 0,
      );
    } catch (e) {
      _error = 'Error al cargar notificaciones: $e';
      debugPrint('❌ Error en loadBandeja: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ─── Tiempo real ───────────────────────────────────────────────────

  int _pantallasAbiertas = 0;
  Timer? _debounceRecarga;

  /// La pantalla de notificaciones avisa cuándo está visible, para recargar
  /// la lista solo entonces (no en cada evento con la pantalla cerrada).
  void pantallaAbierta() => _pantallasAbiertas++;
  void pantallaCerrada() {
    if (_pantallasAbiertas > 0) _pantallasAbiertas--;
  }

  /// Llega un evento por WebSocket: actualizar el contador y, si la pantalla
  /// está abierta, la lista (con espera corta para agrupar eventos seguidos;
  /// el backend guarda en BD y emite casi a la vez).
  void onEventoTiempoReal() {
    loadStats();
    if (_pantallasAbiertas == 0) return;
    _debounceRecarga?.cancel();
    _debounceRecarga = Timer(const Duration(milliseconds: 800), () {
      if (_pantallasAbiertas > 0) _recargarSilencioso();
    });
  }

  /// Recarga la bandeja sin mostrar el indicador de carga.
  Future<void> _recargarSilencioso() async {
    try {
      final bandeja = await _service.getBandeja();
      _notifications = bandeja.items;
      _porCategoria = bandeja.porCategoria;
      _setNoLeidas(bandeja.noLeidas);
      notifyListeners();
    } catch (e) {
      debugPrint('❌ Error recargando bandeja: $e');
    }
  }

  @override
  void dispose() {
    _debounceRecarga?.cancel();
    super.dispose();
  }

  /// Cargar estadísticas (contador de no leídas para el badge)
  Future<void> loadStats() async {
    try {
      _stats = await _service.getStats();
      notifyListeners();
    } catch (e) {
      debugPrint('❌ Error en loadStats: $e');
    }
  }

  /// Marcar notificación como leída
  Future<bool> markAsRead(int notificationId) async {
    final index = _notifications.indexWhere((n) => n.id == notificationId);
    if (index != -1 && _notifications[index].read) return true;

    final success = await _service.markAsRead(notificationId);
    if (success) {
      if (index != -1) {
        final n = _notifications[index];
        _notifications[index] = n.copyWith(read: true);
        _descontarNoLeida(n.categoria);
      }
      notifyListeners();
    }
    return success;
  }

  /// Marcar notificación como no leída
  Future<bool> markAsUnread(int notificationId) async {
    final success = await _service.markAsUnread(notificationId);
    if (success) {
      final index = _notifications.indexWhere((n) => n.id == notificationId);
      if (index != -1 && _notifications[index].read) {
        final n = _notifications[index];
        _notifications[index] = n.copyWith(read: false);
        _porCategoria[n.categoria] = (_porCategoria[n.categoria] ?? 0) + 1;
        _setNoLeidas(unreadCount + 1);
      }
      notifyListeners();
    }
    return success;
  }

  /// Marcar todas las notificaciones como leídas
  Future<bool> markAllAsRead() async {
    final success = await _service.markAllAsRead();
    if (success) {
      _notifications = _notifications.map((n) => n.copyWith(read: true)).toList();
      _porCategoria = _porCategoria.map((k, _) => MapEntry(k, 0));
      _setNoLeidas(0);
      notifyListeners();
    }
    return success;
  }

  /// Eliminar una notificación.
  ///
  /// Se quita de la lista al instante (el Dismissible exige que el item salga
  /// del árbol enseguida) y se restaura si el servidor falla.
  Future<bool> deleteNotification(int notificationId) async {
    final index = _notifications.indexWhere((n) => n.id == notificationId);
    AppNotification? quitada;
    if (index != -1) {
      quitada = _notifications.removeAt(index);
      if (!quitada.read) _descontarNoLeida(quitada.categoria);
      notifyListeners();
    }

    final success = await _service.deleteNotification(notificationId);

    if (!success && quitada != null) {
      _notifications.insert(index.clamp(0, _notifications.length), quitada);
      if (!quitada.read) {
        _porCategoria[quitada.categoria] = (_porCategoria[quitada.categoria] ?? 0) + 1;
        _setNoLeidas(unreadCount + 1);
      }
      notifyListeners();
    }
    return success;
  }

  /// Eliminar todas las notificaciones
  Future<bool> deleteAllNotifications() async {
    final success = await _service.deleteAllNotifications();
    if (success) {
      _notifications.clear();
      _porCategoria = {};
      _stats = NotificationStats(total: 0, unread: 0, read: 0);
      notifyListeners();
    }
    return success;
  }

  /// Vaciar todo el estado (al cerrar sesión o cambiar de usuario), para que
  /// el siguiente usuario no vea la lista ni el contador del anterior.
  void reset() {
    _debounceRecarga?.cancel();
    _notifications = [];
    _stats = null;
    _porCategoria = {};
    _error = null;
    _isLoading = false;
    notifyListeners();
  }

  /// Limpiar error
  void clearError() {
    _error = null;
    notifyListeners();
  }

  void _descontarNoLeida(String categoria) {
    final actual = _porCategoria[categoria] ?? 0;
    if (actual > 0) _porCategoria[categoria] = actual - 1;
    _setNoLeidas(unreadCount > 0 ? unreadCount - 1 : 0);
  }

  void _setNoLeidas(int valor) {
    _stats = NotificationStats(
      total: _stats?.total ?? _notifications.length,
      unread: valor,
      read: _stats?.read ?? 0,
    );
  }
}
