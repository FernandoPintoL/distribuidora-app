import 'package:flutter/material.dart';

/// Notificación de la bandeja (`/mis-notificaciones/bandeja` e `/historial`).
///
/// El título y el mensaje los arma el servidor (NotificationPresenter), igual
/// que en la web: la app no necesita conocer la forma de `data` de cada tipo.
class AppNotification {
  final int id;
  final String type;

  /// proformas | entregas | creditos | avisos
  final String categoria;
  final String title;
  final String message;

  /// Ruta de la web (referencia); la app navega con los ids.
  final String? url;
  final int? proformaId;
  final int? ventaId;
  final int? entregaId;

  /// Producto o combo que promociona el aviso.
  final int? productoId;

  /// Imagen del aviso tal como la manda el servidor (absoluta o /storage/…).
  final String? imagenUrl;
  final bool read;
  final DateTime createdAt;

  AppNotification({
    required this.id,
    required this.type,
    required this.categoria,
    required this.title,
    required this.message,
    this.url,
    this.proformaId,
    this.ventaId,
    this.entregaId,
    this.productoId,
    this.imagenUrl,
    required this.read,
    required this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    int? toInt(dynamic v) =>
        v == null ? null : (v is int ? v : int.tryParse('$v'));

    return AppNotification(
      id: toInt(json['id']) ?? 0,
      type: json['type'] as String? ?? '',
      categoria: json['categoria'] as String? ?? 'avisos',
      title: json['titulo'] as String? ?? 'Notificación',
      message: json['mensaje'] as String? ?? '',
      url: json['url'] as String?,
      proformaId: toInt(json['proforma_id']),
      ventaId: toInt(json['venta_id']),
      entregaId: toInt(json['entrega_id']),
      productoId: toInt(json['producto_id']),
      imagenUrl: json['imagen_url'] as String?,
      read: json['leida'] == true,
      createdAt:
          DateTime.tryParse(json['created_at'] as String? ?? '')?.toLocal() ??
          DateTime.now(),
    );
  }

  /// El título sin el emoji que antepone el servidor: la lista ya muestra un
  /// ícono.
  String get titulo => title.replaceFirst(
    RegExp(r'^[\p{So}\p{Sk}\u200D\uFE0F]+\s+', unicode: true),
    '',
  );

  /// Ícono según categoría (con algunos casos especiales por tipo).
  IconData get icon {
    switch (type) {
      case 'proforma.aprobada':
        return Icons.check_circle;
      case 'proforma.rechazada':
        return Icons.cancel;
      case 'proforma.convertida':
        return Icons.shopping_cart;
      case 'proforma.actualizada':
        return Icons.edit_note;
    }
    if (productoId != null || type == 'recurrente.promocion') {
      return Icons.local_offer;
    }
    switch (categoria) {
      case 'proformas':
        return Icons.note_add;
      case 'entregas':
        return Icons.local_shipping;
      case 'creditos':
        return Icons.account_balance_wallet;
      default:
        return Icons.notifications;
    }
  }

  /// Color según categoría (con algunos casos especiales por tipo).
  Color get color {
    switch (type) {
      case 'proforma.aprobada':
        return Colors.green;
      case 'proforma.rechazada':
        return Colors.red;
    }
    switch (categoria) {
      case 'proformas':
        return Colors.orange;
      case 'entregas':
        return Colors.blue;
      case 'creditos':
        return Colors.amber.shade800;
      default:
        return Colors.purple;
    }
  }

  AppNotification copyWith({bool? read}) {
    return AppNotification(
      id: id,
      type: type,
      categoria: categoria,
      title: title,
      message: message,
      url: url,
      proformaId: proformaId,
      ventaId: ventaId,
      entregaId: entregaId,
      productoId: productoId,
      imagenUrl: imagenUrl,
      read: read ?? this.read,
      createdAt: createdAt,
    );
  }
}

/// Estadísticas de notificaciones
class NotificationStats {
  final int total;
  final int unread;
  final int read;

  NotificationStats({
    required this.total,
    required this.unread,
    required this.read,
  });

  factory NotificationStats.fromJson(Map<String, dynamic> json) {
    return NotificationStats(
      total: json['total'] as int? ?? 0,
      unread: json['unread'] as int? ?? 0,
      read: json['read'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {'total': total, 'unread': unread, 'read': read};
  }
}
