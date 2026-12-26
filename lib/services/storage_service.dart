import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/movimiento.dart';

class ResultadoImportacion {
  final List<Movimiento> movimientos;
  final double? ultimaCotizacionUSD;

  ResultadoImportacion({required this.movimientos, this.ultimaCotizacionUSD});
}

class StorageService {
  static const _claveMovimientos = 'movimientos_v1';
  static const _claveUltimaCotizacion = 'ultima_cotizacion_usd_v1';

  Future<List<Movimiento>> cargarMovimientos() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_claveMovimientos);
    if (raw == null || raw.isEmpty) return [];

    final List<dynamic> lista = jsonDecode(raw) as List<dynamic>;
    return lista
        .map((item) => Movimiento.fromMap(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> guardarMovimientos(List<Movimiento> movimientos) async {
    final prefs = await SharedPreferences.getInstance();
    final listaMap = movimientos.map((m) => m.toMap()).toList();
    await prefs.setString(_claveMovimientos, jsonEncode(listaMap));
  }

  Future<double?> cargarUltimaCotizacionUSD() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble(_claveUltimaCotizacion);
  }

  Future<void> guardarUltimaCotizacionUSD(double cotizacion) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_claveUltimaCotizacion, cotizacion);
  }

  // --- BACKUP EN JSON ---

  Future<void> exportarBackupJSON(List<Movimiento> movimientos) async {
    final ultimaCot = await cargarUltimaCotizacionUSD();
    final payload = {
      'app': 'Control de Finanzas AB',
      'version': 1,
      'fechaExportacion': DateTime.now().toIso8601String(),
      'ultimaCotizacionUSD': ultimaCot,
      'movimientos': movimientos.map((m) => m.toMap()).toList(),
    };

    final jsonString = const JsonEncoder.withIndent('  ').convert(payload);
    final dir = await getTemporaryDirectory();
    final ahora = DateTime.now();
    final nombreArchivo =
        'backup_finanzas_${ahora.year}-${ahora.month.toString().padLeft(2, '0')}-${ahora.day.toString().padLeft(2, '0')}.json';
    final archivo = File('${dir.path}/$nombreArchivo');

    await archivo.writeAsString(jsonString, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(archivo.path, mimeType: 'application/json')],
        text: 'Backup de Control de Finanzas AB',
      ),
    );
  }

  Future<ResultadoImportacion?> importarBackupJSON() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );

    if (result.isEmpty || result.single.path == null) {
      return null; // El usuario canceló la selección
    }

    final file = File(result.single.path!);
    final contenido = await file.readAsString();
    final dynamic decoded = jsonDecode(contenido);

    List<dynamic> listaRaw;
    double? ultimaCot;

    if (decoded is Map<String, dynamic> && decoded.containsKey('movimientos')) {
      listaRaw = decoded['movimientos'] as List<dynamic>;
      ultimaCot = (decoded['ultimaCotizacionUSD'] as num?)?.toDouble();
    } else if (decoded is List<dynamic>) {
      // Compatibilidad por si alguna vez importás solo la lista de movimientos
      listaRaw = decoded;
    } else {
      throw const FormatException(
        'El archivo JSON no tiene un formato válido.',
      );
    }

    final movimientos = listaRaw
        .map((item) => Movimiento.fromMap(item as Map<String, dynamic>))
        .toList();

    return ResultadoImportacion(
      movimientos: movimientos,
      ultimaCotizacionUSD: ultimaCot,
    );
  }

  // --- EXPORTACIÓN A CSV ---

  String _escaparCSV(String valor) {
    if (valor.contains(';') || valor.contains('"') || valor.contains('\n')) {
      return '"${valor.replaceAll('"', '""')}"';
    }
    return valor;
  }

  String _numComa(double valor) =>
      valor.toStringAsFixed(2).replaceAll('.', ',');

  String _fechaISO(DateTime f) =>
      '${f.year}-${f.month.toString().padLeft(2, '0')}-${f.day.toString().padLeft(2, '0')}';

  Future<void> exportarCSV(List<Movimiento> movimientos) async {
    final ingresos =
        movimientos.where((m) => m.tipo == TipoMovimiento.ingreso).toList()
          ..sort((a, b) => a.fecha.compareTo(b.fecha));

    final gastos =
        movimientos.where((m) => m.tipo == TipoMovimiento.gasto).toList()
          ..sort((a, b) => a.fecha.compareTo(b.fecha));

    final ingresosARS = ingresos
        .where((m) => m.moneda == Moneda.ars)
        .fold(0.0, (s, m) => s + m.monto);
    final ingresosUSD = ingresos
        .where((m) => m.moneda == Moneda.usd)
        .fold(0.0, (s, m) => s + m.monto);

    final gastosARS = gastos
        .where((m) => m.moneda == Moneda.ars)
        .fold(0.0, (s, m) => s + m.monto);
    final gastosUSD = gastos
        .where((m) => m.moneda == Moneda.usd)
        .fold(0.0, (s, m) => s + m.monto);

    final gastosUSDEnARS = gastos
        .where((m) => m.moneda == Moneda.usd)
        .fold(0.0, (s, m) => s + m.montoEnARS);

    final disponibleARS = ingresosARS - gastosARS - gastosUSDEnARS;
    final tasaAhorroARS = ingresosARS > 0
        ? (disponibleARS / ingresosARS) * 100
        : 0.0;
    final tasaAhorroUSD = ingresosUSD > 0
        ? ((ingresosUSD - gastosUSD) / ingresosUSD) * 100
        : 0.0;

    final cotizacionGuardada = await cargarUltimaCotizacionUSD();
    final cotizacionRef =
        cotizacionGuardada ??
        (movimientos.any((m) => m.moneda == Moneda.usd)
            ? movimientos.lastWhere((m) => m.moneda == Moneda.usd).cotizacionUSD
            : 0.0);

    final buffer = StringBuffer();

    buffer.writeln(
      'CONTROL FINANCIERO: INGRESOS, GASTOS Y AHORRO;;;;;;;;;;;;;ANÁLISIS BIMONETARIO · ARS / USD',
    );
    buffer.writeln('');

    buffer.writeln(
      'INGRESOS TOTALES;;;GASTOS TOTALES;;;DISPONIBLE PARA AHORRAR;;;% TASA DE AHORRO;;;COTIZACIÓN USD;',
    );
    buffer.writeln(
      'ARS;${_numComa(ingresosARS)};;ARS;${_numComa(gastosARS)};;ARS;${_numComa(disponibleARS)};;ARS;${tasaAhorroARS.toStringAsFixed(1).replaceAll('.', ',')}%;;Cotización USD;${_numComa(cotizacionRef)}',
    );
    buffer.writeln(
      'USD;${_numComa(ingresosUSD)};;USD;${_numComa(gastosUSD)};;;;;USD;${tasaAhorroUSD.toStringAsFixed(1).replaceAll('.', ',')}%;;Gastos USD en ARS;${_numComa(gastosUSDEnARS)}',
    );
    buffer.writeln('');

    buffer.writeln(
      'Fecha;Concepto;Categoría;Moneda;Monto;;Fecha de Pago;Concepto;Categoría;Medio de Pago;Moneda;Monto',
    );

    final maxFilas = math.max(ingresos.length, gastos.length);
    for (int i = 0; i < maxFilas; i++) {
      String colIngreso = ';;;;';
      if (i < ingresos.length) {
        final ing = ingresos[i];
        final mon = ing.moneda == Moneda.usd ? 'USD' : 'ARS';
        colIngreso =
            '${_fechaISO(ing.fecha)};${_escaparCSV(ing.descripcion)};${_escaparCSV(ing.categoria)};$mon;${_numComa(ing.monto)}';
      }

      String colGasto = ';;;;;';
      if (i < gastos.length) {
        final gas = gastos[i];
        final mon = gas.moneda == Moneda.usd ? 'USD' : 'ARS';
        final medio = gas.medioPago?.etiqueta ?? '';
        colGasto =
            '${_fechaISO(gas.fecha)};${_escaparCSV(gas.descripcion)};${_escaparCSV(gas.categoria)};${_escaparCSV(medio)};$mon;${_numComa(gas.monto)}';
      }

      buffer.writeln('$colIngreso;;$colGasto');
    }

    final dir = await getTemporaryDirectory();
    final ahora = DateTime.now();
    final nombreArchivo =
        'gestion_financiera_${ahora.year}-${ahora.month.toString().padLeft(2, '0')}-${ahora.day.toString().padLeft(2, '0')}.csv';
    final archivo = File('${dir.path}/$nombreArchivo');

    await archivo.writeAsString('\uFEFF${buffer.toString()}', flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(archivo.path, mimeType: 'text/csv')],
        text: 'Exportación de Control Financiero (ARS / USD)',
      ),
    );
  }
}
