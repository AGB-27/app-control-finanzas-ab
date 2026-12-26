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
  final TextEditingController _busquedaController = TextEditingController();

  late DateTime _mesSeleccionado;
  double? _ultimaCotizacionUSD;
  bool _cargando = true;

  String _textoBusqueda = '';
  MedioPago? _filtroMedioPago; // null = Todos

  @override
  void initState() {
    super.initState();
    final ahora = DateTime.now();
    _mesSeleccionado = DateTime(ahora.year, ahora.month);
    _cargarDatos();
  }

  @override
  void dispose() {
    _busquedaController.dispose();
    super.dispose();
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
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error al exportar CSV: $e')));
    }
  }

  Future<void> _exportarBackupJSON() async {
    if (_movimientos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No hay movimientos para respaldar todavía.'),
        ),
      );
      return;
    }

    try {
      await _storage.exportarBackupJSON(_movimientos);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error al exportar backup: $e')));
    }
  }

  Future<void> _importarBackupJSON() async {
    try {
      final resultado = await _storage.importarBackupJSON();
      if (resultado == null || !mounted) return;

      final confirmar = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('¿Restaurar backup?'),
          content: Text(
            'Se encontraron ${resultado.movimientos.length} movimientos en el archivo.\n\n'
            'Esto va a reemplazar los datos actuales en este teléfono.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Restaurar'),
            ),
          ],
        ),
      );

      if (confirmar == true && mounted) {
        setState(() {
          _movimientos
            ..clear()
            ..addAll(resultado.movimientos);
          if (resultado.ultimaCotizacionUSD != null) {
            _ultimaCotizacionUSD = resultado.ultimaCotizacionUSD;
          }
        });
        await _storage.guardarMovimientos(_movimientos);
        if (resultado.ultimaCotizacionUSD != null) {
          await _storage.guardarUltimaCotizacionUSD(
            resultado.ultimaCotizacionUSD!,
          );
        }

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Backup restaurado (${resultado.movimientos.length} movimientos).',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error al importar backup: $e')));
    }
  }

  List<Movimiento> get _movimientosDelMes {
    final filtrados = _movimientos
        .where(
          (m) =>
              m.fecha.year == _mesSeleccionado.year &&
              m.fecha.month == _mesSeleccionado.month,
        )
        .toList();
    filtrados.sort((a, b) => b.fecha.compareTo(a.fecha));
    return filtrados;
  }

  List<Movimiento> get _movimientosFiltrados {
    final consulta = _textoBusqueda.trim().toLowerCase();

    return _movimientosDelMes.where((m) {
      // Filtro por medio de pago (solo aplica a gastos; si hay un medio seleccionado, oculta ingresos)
      if (_filtroMedioPago != null) {
        if (m.tipo != TipoMovimiento.gasto || m.medioPago != _filtroMedioPago) {
          return false;
        }
      }

      // Filtro por texto (busca en descripción o categoría)
      if (consulta.isNotEmpty) {
        final enDescripcion = m.descripcion.toLowerCase().contains(consulta);
        final enCategoria = m.categoria.toLowerCase().contains(consulta);
        if (!enDescripcion && !enCategoria) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  bool get _hayFiltrosActivos =>
      _textoBusqueda.trim().isNotEmpty || _filtroMedioPago != null;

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

  void _limpiarFiltros() {
    setState(() {
      _busquedaController.clear();
      _textoBusqueda = '';
      _filtroMedioPago = null;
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
    final movimientosFiltrados = _movimientosFiltrados;
    final tieneIngresos = movimientosMes.any(
      (m) => m.tipo == TipoMovimiento.ingreso,
    );

    // Subtotal neto de los movimientos que están visibles con el filtro actual
    final subtotalFiltrado = movimientosFiltrados.fold<double>(
      0.0,
      (suma, m) => m.tipo == TipoMovimiento.ingreso
          ? suma + m.montoEnARS
          : suma - m.montoEnARS,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Control de Finanzas AB'),
        centerTitle: false,
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            tooltip: 'Opciones y backups',
            onSelected: (opcion) {
              if (opcion == 'csv') _exportarCSV();
              if (opcion == 'export_json') _exportarBackupJSON();
              if (opcion == 'import_json') _importarBackupJSON();
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'csv',
                child: ListTile(
                  leading: Icon(Icons.table_chart_outlined),
                  title: Text('Exportar CSV'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuDivider(),
              PopupMenuItem(
                value: 'export_json',
                child: ListTile(
                  leading: Icon(Icons.save_alt_rounded),
                  title: Text('Exportar backup (JSON)'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'import_json',
                child: ListTile(
                  leading: Icon(Icons.restore_rounded),
                  title: Text('Importar backup (JSON)'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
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
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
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
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: colors.onSurfaceVariant),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            formatearARS(_disponible),
                            style: Theme.of(context).textTheme.headlineLarge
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

                // Gráficos de torta por categoría + por medio de pago
                GraficoTortaGastos(
                  movimientosDelMes: movimientosMes,
                  totalIngresos: _totalIngresos,
                  totalGastos: _totalGastos,
                ),

                // Encabezado del listado
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Movimientos',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      if (movimientosMes.isNotEmpty)
                        Text(
                          _hayFiltrosActivos
                              ? '${movimientosFiltrados.length} de ${movimientosMes.length}'
                              : '${movimientosMes.length} registros',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: colors.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),

                // Barra de búsqueda y filtros por medio de pago (solo si hay movimientos en el mes)
                if (movimientosMes.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: TextField(
                      controller: _busquedaController,
                      onChanged: (valor) =>
                          setState(() => _textoBusqueda = valor),
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Buscar por descripción o categoría...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _textoBusqueda.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded),
                                tooltip: 'Limpiar búsqueda',
                                onPressed: () {
                                  setState(() {
                                    _busquedaController.clear();
                                    _textoBusqueda = '';
                                  });
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: colors.surfaceContainerHighest,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: const Text('Todos'),
                            selected: _filtroMedioPago == null,
                            onSelected: (_) =>
                                setState(() => _filtroMedioPago = null),
                          ),
                        ),
                        ...MedioPago.values.map(
                          (medio) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              label: Text(medio.etiqueta),
                              selected: _filtroMedioPago == medio,
                              onSelected: (seleccionado) => setState(() {
                                _filtroMedioPago = seleccionado ? medio : null;
                              }),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_hayFiltrosActivos && movimientosFiltrados.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _filtroMedioPago != null
                                ? 'Total en ${_filtroMedioPago!.etiqueta}'
                                : 'Total filtrado',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: colors.onSurfaceVariant,
                                  fontWeight: FontWeight.w500,
                                ),
                          ),
                          Text(
                            '${subtotalFiltrado >= 0 ? '+' : '-'}${formatearARS(subtotalFiltrado.abs())}',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: subtotalFiltrado >= 0
                                      ? Colors.greenAccent.shade400
                                      : Colors.redAccent.shade200,
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 6),
                ],

                // Listado o estados vacíos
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
                          style: Theme.of(context).textTheme.bodyMedium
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
                else if (movimientosFiltrados.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.search_off_rounded,
                          size: 48,
                          color: colors.onSurfaceVariant,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No hay movimientos que coincidan con el filtro.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 12),
                        TextButton.icon(
                          onPressed: _limpiarFiltros,
                          icon: const Icon(Icons.filter_alt_off_rounded),
                          label: const Text('Limpiar filtros'),
                        ),
                      ],
                    ),
                  )
                else
                  ...movimientosFiltrados.map((mov) {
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
                          child: const Icon(
                            Icons.delete_outline,
                            color: Colors.white,
                          ),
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
                              backgroundColor: colorMonto.withValues(
                                alpha: 0.15,
                              ),
                              child: Icon(
                                esIngreso
                                    ? Icons.trending_up_rounded
                                    : Icons.trending_down_rounded,
                                color: colorMonto,
                              ),
                            ),
                            title: Text(
                              mov.descripcion,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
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
          tipoInicial: tieneIngresos
              ? TipoMovimiento.gasto
              : TipoMovimiento.ingreso,
        ),
        icon: const Icon(Icons.add),
        label: Text(tieneIngresos ? 'Nuevo movimiento' : 'Cargar ingreso'),
      ),
    );
  }
}
