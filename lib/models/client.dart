import 'package:flutter/widgets.dart';

import 'localidad.dart';
import 'ventana_entrega_cliente.dart';
import 'categoria_cliente.dart';
import 'user.dart'; // ✅ NUEVO: Importar modelo User

class Client {
  final int id;
  final int? userId;
  final String nombre;
  final String? razonSocial;
  final String? nit;
  final String? email;
  final String? telefono;
  final double? limiteCredito;
  // ✅ NUEVO: Crédito utilizado (del backend: credito_utilizado)
  final double? creditoUtilizado;
  // ✅ NUEVO: Información detallada de crédito
  final double? saldoCredito;
  final double? cuentasPorCobrarActivas;
  final double? cuentasPorCobrarPorAprobar;
  final double? creditoTotalComprometido;
  final double? creditoDisponible;
  final bool puedeTenerCredito;
  final bool aceptaWhatsapp;
  final int? localidadId;
  final double? latitud;
  final double? longitud;
  final bool activo;
  final String? fechaRegistro;
  final String? observaciones;
  final List<ClientAddress>? direcciones;
  final String? fotoPerfil;
  final String? ciAnverso;
  final String? ciReverso;
  final String? codigoCliente;
  final dynamic localidad;
  final List<VentanaEntregaCliente>? ventanasEntrega;
  final List<CategoriaCliente>? categorias;
  final User? user; // ✅ NUEVO: Usuario del cliente (contiene usernick)

  Client({
    required this.id,
    this.userId,
    required this.nombre,
    this.razonSocial,
    this.nit,
    this.email,
    this.telefono,
    /* this.whatsapp,
    this.fechaNacimiento,
    this.genero, */
    this.limiteCredito,
    this.creditoUtilizado,
    this.saldoCredito,
    this.cuentasPorCobrarActivas,
    this.cuentasPorCobrarPorAprobar,
    this.creditoTotalComprometido,
    this.creditoDisponible,
    this.puedeTenerCredito = false,
    this.aceptaWhatsapp = false,
    this.localidadId,
    this.latitud,
    this.longitud,
    required this.activo,
    this.fechaRegistro,
    this.observaciones,
    this.direcciones,
    this.fotoPerfil,
    this.ciAnverso,
    this.ciReverso,
    this.codigoCliente,
    this.localidad,
    this.ventanasEntrega,
    this.categorias,
    this.user, // ✅ NUEVO: Usuario del cliente
  });

  factory Client.fromJson(Map<String, dynamic> json) {
    return Client(
      id: json['id'] is int
          ? json['id']
          : int.tryParse(json['id'].toString()) ?? 0,
      userId: json['user_id'] != null
          ? (json['user_id'] is int
                ? json['user_id']
                : int.tryParse(json['user_id'].toString()))
          : null,
      nombre: json['nombre'],
      razonSocial: json['razon_social'],
      nit: json['nit'],
      email: json['email'],
      telefono: json['telefono'],
      // whatsapp: json['whatsapp'],
      // fechaNacimiento: json['fecha_nacimiento'],
      // genero: json['genero'],
      limiteCredito: json['limite_credito'] != null
          ? double.tryParse(json['limite_credito'].toString()) ?? 0.0
          : null,
      // ✅ NUEVO: Parsear crédito utilizado (campo que retorna el backend)
      creditoUtilizado: json['credito_utilizado'] != null
          ? double.tryParse(json['credito_utilizado'].toString()) ?? 0.0
          : null,
      // ✅ NUEVO: Información detallada de crédito desde backend
      saldoCredito: json['saldo_credito'] != null
          ? double.tryParse(json['saldo_credito'].toString())
          : null,
      cuentasPorCobrarActivas: json['cuentas_por_cobrar_activas'] != null
          ? double.tryParse(json['cuentas_por_cobrar_activas'].toString())
          : null,
      cuentasPorCobrarPorAprobar: json['cuentas_por_cobrar_por_aprobar'] != null
          ? double.tryParse(json['cuentas_por_cobrar_por_aprobar'].toString())
          : null,
      creditoTotalComprometido: json['credito_total_comprometido'] != null
          ? double.tryParse(json['credito_total_comprometido'].toString())
          : null,
      creditoDisponible: json['credito_disponible'] != null
          ? double.tryParse(json['credito_disponible'].toString())
          : null,
      // ✅ Aceptar ambas variantes: puede_tener_credito y puede_atener_credito
      puedeTenerCredito:
          json['puede_tener_credito'] ?? json['puede_atener_credito'] ?? false,
      aceptaWhatsapp: json['acepta_whatsapp'] == true,
      localidadId: json['localidad_id'] != null
          ? (json['localidad_id'] is int
                ? json['localidad_id']
                : int.tryParse(json['localidad_id'].toString()))
          : null,
      latitud: json['latitud'] != null
          ? double.tryParse(json['latitud'].toString())
          : null,
      longitud: json['longitud'] != null
          ? double.tryParse(json['longitud'].toString())
          : null,
      activo: json['activo'] ?? true,
      fechaRegistro: json['fecha_registro'],
      observaciones: json['observaciones'],
      direcciones: json['direcciones'] != null
          ? json['direcciones'] is List
                ? (json['direcciones'] as List)
                      .map((d) => ClientAddress.fromJson(d))
                      .toList()
                : json['direcciones'] is Map<String, dynamic>
                ? [ClientAddress.fromJson(json['direcciones'])]
                : null
          : null,
      fotoPerfil: json['foto_perfil'],
      ciAnverso: json['ci_anverso'],
      ciReverso: json['ci_reverso'],
      codigoCliente: json['codigo_cliente'],
      localidad: json['localidad'] is Map<String, dynamic>
          ? Localidad.fromJson(json['localidad'])
          : json['localidad'],
      ventanasEntrega: json['ventanas_entrega'] is List
          ? (json['ventanas_entrega'] as List)
                .map((v) => VentanaEntregaCliente.fromJson(v))
                .toList()
          : null,
      categorias: json['categorias'] is List
          ? (json['categorias'] as List)
                .map((c) => CategoriaCliente.fromJson(c))
                .toList()
          : null,
      user: json['user'] is Map<String, dynamic> // ✅ NUEVO: Parsear usuario
          ? User.fromJson(json['user'])
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'nombre': nombre,
      'razon_social': razonSocial,
      'nit': nit,
      'email': email,
      'telefono': telefono,
      /* 'whatsapp': whatsapp,
      'fecha_nacimiento': fechaNacimiento,
      'genero': genero, */
      'limite_credito': limiteCredito,
      'credito_utilizado': creditoUtilizado,
      'saldo_credito': saldoCredito,
      'cuentas_por_cobrar_activas': cuentasPorCobrarActivas,
      'cuentas_por_cobrar_por_aprobar': cuentasPorCobrarPorAprobar,
      'credito_total_comprometido': creditoTotalComprometido,
      'credito_disponible': creditoDisponible,
      'puede_tener_credito': puedeTenerCredito,
      'acepta_whatsapp': aceptaWhatsapp,
      'localidad_id': localidadId,
      'latitud': latitud,
      'longitud': longitud,
      'activo': activo,
      'fecha_registro': fechaRegistro,
      'observaciones': observaciones,
      'direcciones': direcciones?.map((d) => d.toJson()).toList(),
      'foto_perfil': fotoPerfil,
      'ci_anverso': ciAnverso,
      'ci_reverso': ciReverso,
      'codigo_cliente': codigoCliente,
      'localidad': localidad,
      'ventanas_entrega': ventanasEntrega?.map((v) => v.toJson()).toList(),
      'categorias': categorias?.map((c) => c.toJson()).toList(),
      'user': user, // ✅ NUEVO: Usuario del cliente
    };
  }
}

class ClientAddress {
  final int? id;
  final int? clienteId;
  final String? direccion; // ✅ Ahora nullable - usuario puede registrar solo con coordenadas
  final String? observaciones;
  final String? ciudad;
  final String? departamento;
  final String? codigoPostal;
  final double? latitud;
  final double? longitud;
  final int? localidadId;
  final Localidad? localidad;
  final bool esPrincipal;
  final bool? activa;
  final String? createdAt;
  final String? updatedAt;

  ClientAddress({
    this.id,
    this.clienteId,
    this.direccion, // ✅ Ahora opcional
    this.observaciones,
    this.ciudad,
    this.departamento,
    this.codigoPostal,
    this.latitud,
    this.longitud,
    this.localidadId,
    this.localidad,
    required this.esPrincipal,
    this.activa = true, // ✅ Valor por defecto
    this.createdAt,
    this.updatedAt,
  });

  /// Está marcada en el mapa; el servidor a veces manda 0, 0 si no lo está.
  bool get tienePunto =>
      latitud != null && longitud != null && (latitud != 0 || longitud != 0);

  factory ClientAddress.fromJson(Map<String, dynamic> json) {
    return ClientAddress(
      id: json['id'] != null
          ? (json['id'] is int
                ? json['id']
                : int.tryParse(json['id'].toString()))
          : null,
      clienteId: json['cliente_id'] != null
          ? (json['cliente_id'] is int
                ? json['cliente_id']
                : int.tryParse(json['cliente_id'].toString()))
          : null,
      direccion: json['direccion'],
      observaciones: json['observaciones'],
      ciudad: json['ciudad'],
      departamento: json['departamento'],
      codigoPostal: json['codigo_postal'],
      latitud: json['latitud'] != null
          ? double.tryParse(json['latitud'].toString())
          : null,
      longitud: json['longitud'] != null
          ? double.tryParse(json['longitud'].toString())
          : null,
      localidadId: json['localidad_id'] != null
          ? (json['localidad_id'] is int
                ? json['localidad_id']
                : int.tryParse(json['localidad_id'].toString()))
          : null,
      localidad: json['localidad'] != null
          ? Localidad.fromJson(json['localidad'])
          : null,
      esPrincipal: json['es_principal'] ?? false,
      activa: json['activa'],
      createdAt: json['created_at'],
      updatedAt: json['updated_at'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'cliente_id': clienteId,
      'direccion': direccion,
      'observaciones': observaciones,
      'ciudad': ciudad,
      'departamento': departamento,
      'codigo_postal': codigoPostal,
      'latitud': latitud,
      'longitud': longitud,
      'localidad_id': localidadId,
      'localidad': localidad?.toJson(),
      'es_principal': esPrincipal,
      'activa': activa ?? true, // ✅ Valor por defecto si es null
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}
