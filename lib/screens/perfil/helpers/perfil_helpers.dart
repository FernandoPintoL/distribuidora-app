import 'package:flutter/material.dart';

/// Helpers para la pantalla de perfil
/// Contiene métodos de utilidad compartidos entre widgets

String getPrimaryRole(dynamic user) {
  final roles = user?.roles ?? [];
  if (roles.isEmpty) return 'Usuario';

  // Prioridad: Admin > Preventista > Chofer > Cliente
  if (roles.contains('Admin')) return 'Admin';
  if (roles.contains('Preventista')) return 'Preventista';
  if (roles.contains('Chofer')) return 'Chofer';
  if (roles.contains('Cliente')) return 'Cliente';

  return roles.first.toString();
}

Color getRoleColor(String role) {
  switch (role.toLowerCase()) {
    case 'admin':
      return Colors.red;
    case 'preventista':
      return Colors.orange;
    case 'cliente':
      return Colors.teal;
    case 'chofer':
      return Colors.green;
    default:
      return Colors.grey;
  }
}

IconData getRolePrimaryIcon(String role) {
  switch (role.toLowerCase()) {
    case 'admin':
      return Icons.security;
    case 'preventista':
      return Icons.business_center;
    case 'cliente':
      return Icons.shopping_bag;
    case 'chofer':
      return Icons.local_shipping;
    default:
      return Icons.person;
  }
}

String getRoleLabel(String role) {
  switch (role.toLowerCase()) {
    case 'admin':
      return 'Administrador';
    case 'preventista':
      return 'Preventista';
    case 'cliente':
      return 'Cliente';
    case 'chofer':
      return 'Chofer';
    default:
      return role;
  }
}
