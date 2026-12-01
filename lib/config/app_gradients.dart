import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Colores sólidos por rol/variante (Flat Design).
///
/// ANTES eran degradados; ahora cada entrada es un Color plano.
/// Se mantienen los nombres para no romper las pantallas que las usan:
/// usar con `color:` (BoxDecoration) en lugar de `gradient:`.
class AppGradients {
  AppGradients._(); // Constructor privado

  /// Color principal (acciones principales)
  static const Color primary = AppColors.primary;

  /// Verde/azul principal para acciones
  static const Color green = AppColors.primaryLight;

  /// Dorado para información y estados secundarios
  static const Color teal = AppColors.secondary;

  /// Cliente
  static const Color blue = AppColors.clientePrimary;

  /// Chofer
  static const Color greenDark = AppColors.choferPrimary;

  /// Preventista
  static const Color orange = AppColors.preventistaPrimary;

  /// Admin
  static const Color red = AppColors.adminPrimary;

  /// Usuario sin rol
  static const Color grey = AppColors.defaultPrimary;

  /// Color sólido según el rol del usuario
  static Color getRoleColor(String role) {
    return AppColors.getRolePrimaryColor(role);
  }
}
