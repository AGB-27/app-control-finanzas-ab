import 'package:flutter/material.dart';

import '../models/movimiento.dart';
import '../services/storage_service.dart';
import '../utils/formatters.dart';
import '../widgets/formulario_movimiento.dart';
import '../widgets/grafico_torta_gastos.dart';
import '../widgets/indicador_resumen.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final StorageService _storage = StorageService();
  final List<Movimiento> _movimientos = [];
  late DateTime _mesSeleccionado;
  double? _ultimaCotizacionUSD;
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    final ahora = DateTime.now();
    _mesSeleccionado = DateTime(ahora.year, ahora.month);
    _cargarDatos();
  }

  Future<void> _cargarDatos() async {
    final guardados = await _storage.cargarMovimientos();
    final ultimaCot = await _storage.cargarUltimaCotizacionUSD();
    if (!mounted) return;
    setState(() {
      _movimientos
        ..clear()
        ..addAll(guardados);
      _ultimaCotizacionUSD = ultimaCot;
      _cargando = false;
    });
  }

  Future<void> _exportarCSV() async {
    if (_movimientos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No hay movimientos para exportar todavía.'),
        ),
      );
      return;
    }

    try {
      await _storage.exportarCSV(_movimientos);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al exportar CSV: $e'),
        ),
      );
    }
  }

  List<Movimiento> get _movimientosDelMes {
    final filtrados = _movimientos
        .where((m) =>
            m.fecha.year == _mesSeleccionado.year &&
            m.fecha.month == _mesSeleccionado.month)
        .toList();
    filtrados.sort((a, b) => b.fecha.compareTo(a.fecha));
    return filtrados;
  }

  double get _totalIngresos => _movimientosDelMes
      .where((m) => m.tipo == TipoMovimiento.ingreso)
      .fold(0.0, (suma, m) => suma + m.montoEnARS);

  double get _totalGastos => _movimientosDelMes
      .where((m) => m.tipo == TipoMovimiento.gasto)
      .fold(0.0, (suma, m) => suma + m.montoEnARS);

  double get _disponible => _totalIngresos - _totalGastos;

  void _cambiarMes(int delta) {
    setState(() {
      _mesSeleccionado = DateTime(
        _mesSeleccionado.year,
        _mesSeleccionado.month + delta,
      );
    });
  }

  void _guardarMovimiento(Movimiento mov) {
    setState(() {
      final index = _movimientos.indexWhere((m) => m.id == mov.id);
      if (index >= 0) {
        _movimientos[index] = mov;
      } else {
        _movimientos.add(mov);
      }
      if (mov.moneda == Moneda.usd) {
        _ultimaCotizacionUSD = mov.cotizacionUSD;
      }
      _mesSeleccionado = DateTime(mov.fecha.year, mov.fecha.month);
    });
    _storage.guardarMovimientos(_movimientos);
    if (mov.moneda == Moneda.usd) {
      _storage.guardarUltimaCotizacionUSD(mov.cotizacionUSD);
    }
  }

  void _eliminarMovimiento(Movimiento mov) {
    final index = _movimientos.indexOf(mov);
    setState(() {
      _movimientos.removeAt(index);
    });
    _storage.guardarMovimientos(_movimientos);

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Se eliminó "${mov.descripcion}"'),
        action: SnackBarAction(
          label: 'Deshacer',
          onPressed: () {
            setState(() {
              _movimientos.insert(index, mov);
            });
            _storage.guardarMovimientos(_movimientos);
          },
        ),
      ),
    );
  }

  void _abrirFormulario({
    TipoMovimiento tipoInicial = TipoMovimiento.gasto,
    Movimiento? movimientoAEditar,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => FormularioMovimiento(
        tipoInicial: tipoInicial,
        movimientoInicial: movimientoAEditar,
        mesReferencia: _mesSeleccionado,
        ultimaCotizacionUSD: _ultimaCotizacionUSD,
        onGuardar: _guardarMovimiento,
        onEliminar: movimientoAEditar != null
            ? () => _eliminarMovimiento(movimientoAEditar)
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final movimientosMes = _movimientosDelMes;
    final tieneIngresos =
        movimientosMes.any((m) => m.tipo == TipoMovimiento.ingreso);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ordená tus finanzas'),
        centerTitle: false,
        actions: [
          IconButton(
            onPressed: _exportarCSV,
            icon: const Icon(Icons.download_rounded),
            tooltip: 'Exportar a CSV',
          ),
        ],
      ),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                // Selector de Mes y Año
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton.filledTonal(
                        onPressed: () => _cambiarMes(-1),
                        icon: const Icon(Icons.chevron_left_rounded),
                        tooltip: 'Mes anterior',
                      ),
                      Text(
                        formatearMesAnio(_mesSeleccionado),
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      IconButton.filledTonal(
                        onPressed: () => _cambiarMes(1),
                        icon: const Icon(Icons.chevron_right_rounded),
                        tooltip: 'Mes siguiente',
                      ),
                    ],
                  ),
                ),

                // Tarjeta de resumen superior
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Card(
                    elevation: 0,
                    color: colors.surfaceContainerHighest,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Disponible (equivalente en ARS)',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            formatearARS(_disponible),
                            style: Theme.of(context)
                                .textTheme
                                .headlineLarge
                                ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: _disponible < 0
                                      ? Colors.redAccent
                                      : colors.onSurface,
                                ),
                          ),
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              Expanded(
                                child: IndicadorResumen(
                                  titulo: 'Ingresos',
                                  monto: formatearARS(_totalIngresos),
                                  color: Colors.greenAccent.shade400,
                                  icono: Icons.arrow_downward_rounded,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: IndicadorResumen(
                                  titulo: 'Gastos',
                                  monto: formatearARS(_totalGastos),
                                  color: Colors.redAccent.shade200,
                                  icono: Icons.arrow_upward_rounded,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Gráfico de torta por categoría + sobrante (si > 0)
                GraficoTortaGastos(
                  movimientosDelMes: movimientosMes,
                  totalIngresos: _totalIngresos,
                  totalGastos: _totalGastos,
                ),

                // Encabezado del listado
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Movimientos',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      if (movimientosMes.isNotEmpty)
                        Text(
                          '${movimientosMes.length} registros',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                        ),
                    ],
                  ),
                ),

                // Listado o estado vacío
                if (movimientosMes.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.account_balance_wallet_outlined,
                          size: 56,
                          color: colors.onSurfaceVariant,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Sin movimientos en ${formatearMesAnio(_mesSeleccionado)}',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Arrancá cargando tu sueldo o ingreso principal para este mes.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(color: colors.onSurfaceVariant),
                        ),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: () => _abrirFormulario(
                            tipoInicial: TipoMovimiento.ingreso,
                          ),
                          icon: const Icon(Icons.add),
                          label: const Text('Cargar sueldo / ingreso'),
                        ),
                      ],
                    ),
                  )
                else
                  ...movimientosMes.map((mov) {
                    final esIngreso = mov.tipo == TipoMovimiento.ingreso;
                    final colorMonto = esIngreso
                        ? Colors.greenAccent.shade400
                        : Colors.redAccent.shade200;
                    final esUSD = mov.moneda == Moneda.usd;
                    final signo = esIngreso ? '+' : '-';

                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Dismissible(
                        key: ValueKey(mov.id),
                        direction: DismissDirection.endToStart,
                        onDismissed: (_) => _eliminarMovimiento(mov),
                        background: Container(
                          margin: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.red.shade900,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          child: const Icon(Icons.delete_outline,
                              color: Colors.white),
                        ),
                        child: Card(
                          elevation: 0,
                          margin: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            onTap: () => _abrirFormulario(
                              tipoInicial: mov.tipo,
                              movimientoAEditar: mov,
                            ),
                            leading: CircleAvatar(
                              backgroundColor:
                                  colorMonto.withValues(alpha: 0.15),
                              child: Icon(
                                esIngreso
                                    ? Icons.trending_up_rounded
                                    : Icons.trending_down_rounded,
                                color: colorMonto,
                              ),
                            ),
                            title: Text(
                              mov.descripcion,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w500),
                            ),
                            subtitle: Text(
                              [
                                '${mov.categoria}${!esIngreso && mov.medioPago != null ? ' · ${mov.medioPago!.etiqueta}' : ''} · ${formatearFechaCorta(mov.fecha)}',
                                if (esUSD)
                                  '${formatearUSD(mov.monto)} (1 USD = ${formatearARS(mov.cotizacionUSD)})',
                              ].join('\n'),
                            ),
                            isThreeLine: esUSD,
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '$signo${formatearARS(mov.montoEnARS)}',
                                  style: TextStyle(
                                    color: colorMonto,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.edit_outlined,
                                  size: 16,
                                  color: colors.onSurfaceVariant,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrirFormulario(
          tipoInicial:
              tieneIngresos ? TipoMovimiento.gasto : TipoMovimiento.ingreso,
        ),
        icon: const Icon(Icons.add),
        label: Text(tieneIngresos ? 'Nuevo movimiento' : 'Cargar ingreso'),
      ),
    );
  }
}
