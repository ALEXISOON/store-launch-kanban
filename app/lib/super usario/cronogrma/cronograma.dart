import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:login_app/services/api_service.dart';
import 'package:login_app/models/tarjeta.dart';
import 'package:login_app/super%20usario/cards/cards.dart';
import 'package:login_app/super%20usario/panel/panel_graficas.dart';
import 'package:login_app/super%20usario/tabla/home_screen.dart';
import 'package:login_app/ROLES/Operaciones/cards2.dart';
import 'package:login_app/ROLES/A.R/art_screen.dart';
import 'package:login_app/ROLES/CONT/Cont_screen.dart';
import 'package:login_app/ROLES/CX/dsi_screen.dart';

enum StatusFilter { todos, hecho, en_progreso, pendiente }

DateTime normalizeDate(DateTime date) {
  return DateTime.utc(date.year, date.month, date.day);
}

class PlannerScreen extends StatefulWidget {
  final String? processName;
  final BoardRoleMode roleMode;

  const PlannerScreen({
    super.key,
    this.processName,
    this.roleMode = BoardRoleMode.superUsuario,
  });

  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen> {
  final ApiService _apiService = ApiService();
  Map<DateTime, List<Tarjeta>> _events = {};
  List<Tarjeta> _allCards = [];
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  final Map<String, Color> _memberColors = {};
  Timer? _refreshTimer;
  StatusFilter _selectedStatusFilter = StatusFilter.todos;

  @override
  void initState() {
    super.initState();
    initializeDateFormatting('es_ES');
    _selectedDay = normalizeDate(_focusedDay);
    _loadEventsForProcess(forceSetState: true);

    _refreshTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      if (mounted) {
        _loadEventsForProcess();
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  String _cardsSignature(List<Tarjeta> cards) {
    return cards
        .map(
          (c) =>
              '${c.id}:${c.titulo}:${c.estado.name}:${c.miembro}:${c.fechaInicio?.millisecondsSinceEpoch}:${c.fechaVencimiento?.millisecondsSinceEpoch}:${c.fechaCompletado?.millisecondsSinceEpoch}',
        )
        .join('|');
  }

  Future<void> _loadEventsForProcess({bool forceSetState = false}) async {
    if (widget.processName == null) return;
    try {
      final List<Tarjeta> allCards = await _apiService.getCards(
        widget.processName!,
      );
      if (!mounted) return;

      final oldSig = _cardsSignature(_allCards);
      final newSig = _cardsSignature(allCards);

      if (!forceSetState && oldSig == newSig) return;

      final Map<DateTime, List<Tarjeta>> eventsMap = {};
      for (final card in allCards) {
        if (card.fechaInicio != null) {
          final normalizedStartDay = normalizeDate(card.fechaInicio!);
          eventsMap.putIfAbsent(normalizedStartDay, () => []).add(card);
        }
        if (card.fechaVencimiento != null) {
          final normalizedEndDay = normalizeDate(card.fechaVencimiento!);
          if (card.fechaInicio == null ||
              !isSameDay(card.fechaInicio, card.fechaVencimiento)) {
            eventsMap.putIfAbsent(normalizedEndDay, () => []).add(card);
          }
        }
      }

      setState(() {
        _allCards = allCards;
        _events = eventsMap;
      });
    } catch (e) {
      if (forceSetState && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al cargar el cronograma: ${e.toString()}'),
            backgroundColor: Colors.red[800],
          ),
        );
      }
    }
  }

  Future<void> _updateCardStatus(Tarjeta card, EstadoTarjeta nuevoEstado) async {
    if (widget.processName == null) return;
    try {
      final updated = card.copyWith(
        estado: nuevoEstado,
        fechaCompletado:
            nuevoEstado == EstadoTarjeta.hecho ? DateTime.now() : null,
      );
      final result =
          await _apiService.updateCard(widget.processName!, updated);
      if (result != null && mounted) {
        await _loadEventsForProcess(forceSetState: true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Estado de "${card.titulo}" actualizado'),
            backgroundColor: Colors.green[700],
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al actualizar tarea: $e'),
            backgroundColor: Colors.red[800],
          ),
        );
      }
    }
  }

  List<Tarjeta> _getFilteredEventsForDay(DateTime day) {
    final dailyEvents = _events[normalizeDate(day)] ?? [];
    if (_selectedStatusFilter == StatusFilter.todos) {
      return dailyEvents;
    }
    return dailyEvents.where((event) {
      switch (_selectedStatusFilter) {
        case StatusFilter.hecho:
          return event.estado == EstadoTarjeta.hecho;
        case StatusFilter.en_progreso:
          return event.estado == EstadoTarjeta.en_progreso;
        case StatusFilter.pendiente:
          return event.estado == EstadoTarjeta.pendiente;
        default:
          return true;
      }
    }).toList();
  }

  Widget _buildFilterChips() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
      color: Colors.red[800],
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildChip(StatusFilter.todos, 'Todos'),
            _buildChip(StatusFilter.hecho, 'Hecho'),
            _buildChip(StatusFilter.en_progreso, 'En Proceso'),
            _buildChip(StatusFilter.pendiente, 'Pendiente'),
          ],
        ),
      ),
    );
  }

  Widget _buildChip(StatusFilter filter, String label) {
    final bool isSelected = _selectedStatusFilter == filter;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4.0),
      child: FilterChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (bool selected) {
          if (selected) {
            setState(() {
              _selectedStatusFilter = filter;
            });
          }
        },
        backgroundColor: Colors.red[700],
        selectedColor: Colors.white,
        labelStyle: TextStyle(
          color: isSelected ? Colors.red[900] : Colors.white,
          fontWeight: FontWeight.bold,
        ),
        checkmarkColor: Colors.red[900],
      ),
    );
  }

  Widget _buildBoardScreenForRole() {
    switch (widget.roleMode) {
      case BoardRoleMode.operaciones:
        return TableroScreen22(processName: widget.processName);
      case BoardRoleMode.ar:
        return ARTScreen(processName: widget.processName);
      case BoardRoleMode.cont:
        return CONTScreen(processName: widget.processName);
      case BoardRoleMode.cx:
        return DSIScreen(processName: widget.processName);
      case BoardRoleMode.superUsuario:
        return TableroScreen(processName: widget.processName);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedDayEvents = _selectedDay != null
        ? _getFilteredEventsForDay(_selectedDay!)
        : <Tarjeta>[];

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        toolbarHeight: 90,
        automaticallyImplyLeading: false,
        backgroundColor: Colors.red[800],
        elevation: 0,
        title: _buildHeader(),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          tooltip: 'Volver al Tablero',
          onPressed: () {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => _buildBoardScreenForRole()),
            );
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            tooltip: 'Actualizar calendario',
            onPressed: () => _loadEventsForProcess(forceSetState: true),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.menu, color: Colors.white),
            onSelected: (String value) {
              if (value == 'tablero') {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => _buildBoardScreenForRole()),
                );
              } else if (value == 'panel') {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => PanelTrello(
                      processName: widget.processName,
                      roleMode: widget.roleMode,
                    ),
                  ),
                );
              } else if (value == 'tablas') {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => KanbanTaskManager(
                      processName: widget.processName,
                      roleMode: widget.roleMode,
                    ),
                  ),
                );
              }
            },
            itemBuilder: (BuildContext context) => const [
              PopupMenuItem<String>(
                value: 'tablero',
                child: Text('Tablero Kanban'),
              ),
              PopupMenuItem<String>(
                value: 'tablas',
                child: Text('Tablas'),
              ),
              PopupMenuItem<String>(
                value: 'panel',
                child: Text('Panel de Gráficas'),
              ),
            ],
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(50.0),
          child: _buildFilterChips(),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            flex: 3,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(8.0),
              child: TableCalendar<Tarjeta>(
                locale: 'es_ES',
                firstDay: DateTime.utc(2020, 1, 1),
                lastDay: DateTime.utc(2035, 12, 31),
                focusedDay: _focusedDay,
                rowHeight: 74.0,
                eventLoader: _getFilteredEventsForDay,
                startingDayOfWeek: StartingDayOfWeek.monday,
                selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                onDaySelected: (selectedDay, focusedDay) {
                  setState(() {
                    _selectedDay = normalizeDate(selectedDay);
                    _focusedDay = focusedDay;
                  });
                },
                onPageChanged: (focusedDay) {
                  setState(() {
                    _focusedDay = focusedDay;
                  });
                },
                headerVisible: false,
                daysOfWeekStyle: DaysOfWeekStyle(
                  weekdayStyle: TextStyle(
                    color: Colors.grey[800],
                    fontWeight: FontWeight.bold,
                  ),
                  weekendStyle: TextStyle(
                    color: Colors.red[800],
                    fontWeight: FontWeight.bold,
                  ),
                ),
                calendarBuilders: CalendarBuilders(
                  markerBuilder: (context, date, events) =>
                      const SizedBox.shrink(),
                  defaultBuilder: (context, date, _) =>
                      _buildDayCell(date, _getFilteredEventsForDay(date)),
                  todayBuilder: (context, date, _) => _buildDayCell(
                    date,
                    _getFilteredEventsForDay(date),
                    isToday: true,
                  ),
                  selectedBuilder: (context, date, _) => _buildDayCell(
                    date,
                    _getFilteredEventsForDay(date),
                    isSelected: true,
                  ),
                  outsideBuilder: (context, date, _) => Container(
                    margin: const EdgeInsets.all(4.0),
                    decoration: BoxDecoration(
                      color: Colors.grey[200],
                      borderRadius: BorderRadius.circular(8.0),
                    ),
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: Padding(
                        padding: const EdgeInsets.all(6.0),
                        child: Text(
                          '${date.day}',
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Panel inferior con el detalle de las tareas del día seleccionado
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(maxHeight: 190),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 6,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: Row(
                    children: [
                      Icon(Icons.event_note, color: Colors.red[800], size: 20),
                      const SizedBox(width: 8),
                      Text(
                        _selectedDay != null
                            ? 'Tareas del ${DateFormat('dd/MM/yyyy').format(_selectedDay!)} (${selectedDayEvents.length})'
                            : 'Selecciona un día',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Colors.grey[850],
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: selectedDayEvents.isEmpty
                      ? Center(
                          child: Text(
                            'No hay tareas programadas para esta fecha.',
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          itemCount: selectedDayEvents.length,
                          itemBuilder: (context, index) {
                            final card = selectedDayEvents[index];
                            return Card(
                              elevation: 1,
                              margin: const EdgeInsets.symmetric(vertical: 3),
                              child: ListTile(
                                dense: true,
                                leading: Icon(
                                  Icons.circle,
                                  color: _getTaskColor(card.estado, true),
                                  size: 14,
                                ),
                                title: Text(
                                  card.titulo,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                subtitle: Text(
                                  'Responsable: ${card.miembro.isNotEmpty ? card.miembro : "Sin asignar"} • ${card.tiempoRestanteCalculado['text']}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: TextButton.icon(
                                  icon: const Icon(Icons.visibility, size: 16),
                                  label: const Text('Ver / Estado'),
                                  onPressed: () => _showTaskDetailsDialog(card),
                                ),
                                onTap: () => _showTaskDetailsDialog(card),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayCell(
    DateTime date,
    List<Tarjeta> events, {
    bool isToday = false,
    bool isSelected = false,
  }) {
    return Container(
      margin: const EdgeInsets.all(3.0),
      decoration: BoxDecoration(
        color: isSelected ? Colors.red.withValues(alpha: 0.12) : Colors.white,
        border: isToday
            ? Border.all(color: Colors.red[800]!, width: 2.0)
            : (isSelected
                ? Border.all(color: Colors.red[400]!, width: 1.5)
                : null),
        borderRadius: BorderRadius.circular(8.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            spreadRadius: 1,
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 4.0, left: 6.0, right: 6.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${date.day}',
                  style: TextStyle(
                    color: isSelected ? Colors.red[800] : Colors.grey[800],
                    fontSize: 13,
                    fontWeight: isToday || isSelected
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                ),
                if (events.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red[800],
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${events.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: events.isEmpty
                ? const SizedBox.shrink()
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4.0,
                      vertical: 2.0,
                    ),
                    itemCount: events.length,
                    itemBuilder: (context, index) =>
                        _buildEventItem(events[index], date),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'Cronograma - ${widget.processName ?? "Proceso"}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              DateFormat.yMMMM('es_ES').format(_focusedDay).toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(
                    Icons.chevron_left,
                    color: Colors.white,
                    size: 26,
                  ),
                  tooltip: 'Mes anterior',
                  onPressed: () => setState(
                    () => _focusedDay = DateTime(
                      _focusedDay.year,
                      _focusedDay.month - 1,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _focusedDay = DateTime.now();
                    _selectedDay = normalizeDate(_focusedDay);
                  }),
                  child: const Text(
                    'HOY',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.chevron_right,
                    color: Colors.white,
                    size: 26,
                  ),
                  tooltip: 'Mes siguiente',
                  onPressed: () => setState(
                    () => _focusedDay = DateTime(
                      _focusedDay.year,
                      _focusedDay.month + 1,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEventItem(Tarjeta event, DateTime cellDate) {
    final bool isEndDate = event.fechaVencimiento != null &&
        isSameDay(cellDate, event.fechaVencimiento);

    return InkWell(
      onTap: () => _showTaskDetailsDialog(event),
      borderRadius: BorderRadius.circular(4.0),
      child: Container(
        margin: const EdgeInsets.only(bottom: 2.0),
        padding: const EdgeInsets.symmetric(horizontal: 5.0, vertical: 2.0),
        decoration: BoxDecoration(
          color: Colors.grey[850],
          borderRadius: BorderRadius.circular(4.0),
        ),
        child: Row(
          children: [
            Icon(
              Icons.circle,
              color: _getTaskColor(event.estado, isEndDate),
              size: 8,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                event.titulo,
                style: const TextStyle(color: Colors.white, fontSize: 10),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
            if (event.miembro.isNotEmpty) _buildAvatar(event.miembro),
          ],
        ),
      ),
    );
  }

  void _showTaskDetailsDialog(Tarjeta card) {
    EstadoTarjeta estadoSeleccionado = card.estado;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              title: Text(
                card.titulo,
                style: TextStyle(
                  color: Colors.red[800],
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (card.descripcion.isNotEmpty) ...[
                      _buildDetailRow(
                        Icons.description,
                        "Descripción",
                        card.descripcion,
                      ),
                      Divider(color: Colors.grey[300]),
                    ],
                    _buildDetailRow(
                      Icons.person,
                      "Asignado a",
                      card.miembro.isNotEmpty ? card.miembro : "Sin asignar",
                    ),
                    Divider(color: Colors.grey[300]),
                    const Text(
                      "Cambiar Estado:",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.black54,
                      ),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<EstadoTarjeta>(
                      value: estadoSeleccionado,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: EstadoTarjeta.pendiente,
                          child: Text('PENDIENTE'),
                        ),
                        DropdownMenuItem(
                          value: EstadoTarjeta.en_progreso,
                          child: Text('EN PROGRESO'),
                        ),
                        DropdownMenuItem(
                          value: EstadoTarjeta.hecho,
                          child: Text('COMPLETADO (HECHO)'),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setStateDialog(() => estadoSeleccionado = val);
                        }
                      },
                    ),
                    Divider(color: Colors.grey[300]),
                    if (card.fechaInicio != null)
                      _buildDetailRow(
                        Icons.play_arrow,
                        "Fecha de Inicio",
                        DateFormat.yMMMMd('es_ES').format(card.fechaInicio!),
                      ),
                    if (card.fechaVencimiento != null)
                      _buildDetailRow(
                        Icons.event_busy,
                        "Fecha de Vencimiento",
                        DateFormat.yMMMMd('es_ES')
                            .format(card.fechaVencimiento!),
                      ),
                    if (card.fechaCompletado != null)
                      _buildDetailRow(
                        Icons.check_circle,
                        "Fecha de Finalización",
                        DateFormat.yMMMMd('es_ES')
                            .format(card.fechaCompletado!),
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child:
                      Text("Cerrar", style: TextStyle(color: Colors.grey[700])),
                ),
                if (estadoSeleccionado != card.estado)
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red[800],
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () async {
                      Navigator.of(dialogContext).pop();
                      await _updateCardStatus(card, estadoSeleccionado);
                    },
                    child: const Text("Guardar Estado"),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildDetailRow(IconData icon, String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.red[800], size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(color: Colors.grey[600], fontSize: 12),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    color: Colors.grey[800],
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatar(String member) {
    final trimmed = member.trim();
    final initials = trimmed.length >= 2
        ? trimmed.substring(0, 2).toUpperCase()
        : trimmed.toUpperCase();
    if (!_memberColors.containsKey(trimmed)) {
      final random = Random(trimmed.hashCode);
      _memberColors[trimmed] = Color.fromARGB(
        255,
        random.nextInt(150) + 50,
        random.nextInt(150) + 50,
        random.nextInt(150) + 50,
      );
    }
    return CircleAvatar(
      radius: 8,
      backgroundColor: _memberColors[trimmed],
      child: Text(
        initials,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 7,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Color _getTaskColor(EstadoTarjeta estado, bool isEndDate) {
    switch (estado) {
      case EstadoTarjeta.hecho:
        return Colors.green;
      case EstadoTarjeta.en_progreso:
        return Colors.blue;
      case EstadoTarjeta.pendiente:
        return Colors.orange;
    }
  }
}
