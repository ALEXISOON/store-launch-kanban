import 'dart:async';

import 'package:flutter/material.dart';
import 'package:login_app/services/api_service.dart';
import 'package:login_app/super%20usario/cards/cards.dart';
import 'package:login_app/super%20usario/home_page.dart';
import 'package:login_app/models/process.dart';
import 'package:login_app/utils/app_log.dart';

class ProjectsTable extends StatefulWidget {
  final List<Project> projects;
  final ApiService apiService;
  final VoidCallback refreshData;
  final ValueNotifier<String?> processStatusNotifier;
  final bool isLoading;
  final String? errorMessage;

  const ProjectsTable({
    super.key,
    required this.projects,
    required this.apiService,
    required this.refreshData,
    required this.processStatusNotifier,
    required this.isLoading,
    this.errorMessage,
  });

  @override
  State<ProjectsTable> createState() => _ProjectsTableState();
}

class AppData {
  static List<Project>? projects;
  static ApiService? apiService;
  static VoidCallback? refreshData;
  static ValueNotifier<String?>? processStatusNotifier;
  static bool isLoading = false;
  static String? errorMessage;

  static void clear() {
    projects = null;
    apiService = null;
    refreshData = null;
    processStatusNotifier = null;
    isLoading = false;
    errorMessage = null;
  }
}

class _ProjectsTableState extends State<ProjectsTable> {
  final TextEditingController _searchController = TextEditingController();
  List<Project> _projectsFiltered = [];
  Timer? _refreshTimer;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _updateFilteredProjects(widget.projects);
    _searchController.addListener(_filtrarProyectos);
    _startAutoRefresh();
  }

  // Iniciar el temporizador de auto-refresco
  void _startAutoRefresh() {
    _refreshTimer?.cancel(); // Cancelar cualquier temporizador existente
    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (!_isRefreshing) {
        _refreshData();
      }
    });
  }

  // Método para refrescar los datos
  Future<void> _refreshData() async {
    if (_isRefreshing) return;
    
    setState(() {
      _isRefreshing = true;
    });
    
    try {
      widget.refreshData();
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshing = false;
        });
      }
    }
  }

  // Método para actualizar la lista filtrada
  void _updateFilteredProjects(List<Project> newProjects) {
    setState(() {
      _projectsFiltered = newProjects
          .where((p) => p.name.toLowerCase().contains(_searchController.text.toLowerCase()))
          .toList();
    });
  }

  @override
  void didUpdateWidget(ProjectsTable oldWidget) {
    super.didUpdateWidget(oldWidget);
    
    if (widget.projects != oldWidget.projects) {
      AppLog.d("Proyectos actualizados, filtrando...");
      _updateFilteredProjects(widget.projects);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _refreshTimer?.cancel(); // Asegurarse de cancelar el temporizador
    super.dispose();
  }

  void _filtrarProyectos() {
    _updateFilteredProjects(widget.projects);
  }

  @override
  Widget build(BuildContext context) {
    final Color primaryColor = Colors.red[900]!;
    final Color backgroundColor = Colors.white;
    final Color textColor = Colors.black;
    final Color darkGrey = Colors.grey[700]!;
    final Color mediumGrey = Colors.grey[500]!;
    final Color lightGrey = Colors.grey[200]!;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tabla de Proyectos'),
        backgroundColor: primaryColor,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (context) => DashboardPage()),
              (Route<dynamic> route) => false,
            );
          },
        ),
     actions: [
  IconButton(
    icon: _isRefreshing 
        ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            )
          )
        : const Icon(Icons.refresh),
    onPressed: _refreshData,
    tooltip: 'Refrescar datos',
  ),
],
      ),
      body: widget.isLoading
          ? Center(child: CircularProgressIndicator(color: primaryColor))
          : widget.errorMessage != null
          ? Center(
              child: Text(
                widget.errorMessage!,
                style: TextStyle(color: primaryColor),
              ),
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    color: backgroundColor,
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          labelText: 'Buscar Proyecto',
                          labelStyle: TextStyle(color: darkGrey),
                          prefixIcon: Icon(Icons.search, color: primaryColor),
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 8,
                          ),
                          border: OutlineInputBorder(
                            borderSide: BorderSide(color: mediumGrey),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: mediumGrey),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderSide: BorderSide(
                              color: primaryColor,
                              width: 2.0),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: Column(
                      children: [
                        Container(
                          padding: EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: primaryColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Tabla de Proyectos',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: primaryColor,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        
                        Container(
                          decoration: BoxDecoration(
                            color: backgroundColor,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.grey.withValues(alpha: 0.3),
                                spreadRadius: 2,
                                blurRadius: 5,
                                offset: Offset(0, 3),
                              )
                            ],
                          ),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: DataTable(
                              headingRowColor: MaterialStateProperty.resolveWith<Color>(
                                (Set<MaterialState> states) => lightGrey,
                              ),
                              columnSpacing: 20,
                              dataRowMinHeight: 60,
                              dataRowMaxHeight: 80,
                              columns: [
                                DataColumn(
                                  label: Text(
                                    'Nombre',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: textColor,
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    'Estado',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: textColor,
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    'Inicio',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: textColor,
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    'Fin',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: textColor,
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    'Acciones',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: textColor,
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    'Editar',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: textColor,
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    'Eliminar',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: textColor,
                                    ),
                                  ),
                                ),
                              ],
                              rows: _projectsFiltered.map((project) {
                                return DataRow(
                                  cells: [
                                    DataCell(
                                      Container(
                                        constraints: BoxConstraints(maxWidth: 150),
                                        child: Text(
                                          project.name,
                                          style: TextStyle(color: textColor),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Container(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _getStatusColor(project.estado ?? ''),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          _traducirEstado(project.estado ?? 'Sin estado'),
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        _formatStartDate(project.startDate),
                                        style: TextStyle(color: textColor),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        _formatEndDate(project.endDate),
                                        style: TextStyle(color: textColor),
                                      ),
                                    ),
                                    DataCell(
                                      _buildActionButton(
                                        context,
                                        icon: Icons.visibility,
                                        label: 'Detalles',
                                        color: darkGrey,
                                        onPressed: () {
                                          AppData.projects = widget.projects;
                                          AppData.apiService = widget.apiService;
                                          AppData.refreshData = widget.refreshData;
                                          AppData.processStatusNotifier = widget.processStatusNotifier;
                                          AppData.isLoading = widget.isLoading;
                                          AppData.errorMessage = widget.errorMessage;

                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) => TableroScreen(
                                                processName: project.name,
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    DataCell(
                                      _buildActionButton(
                                        context,
                                        icon: Icons.edit,
                                        label: 'Editar',
                                        color: mediumGrey,
                                        onPressed: () => _showEditProjectDialog(context, project),
                                      ),
                                    ),
                                    DataCell(
                                      _buildActionButton(
                                        context,
                                        icon: Icons.delete,
                                        label: 'Eliminar',
                                        color: primaryColor,
                                        onPressed: () {
                                          _confirmDeleteProcess(context, project.name);
                                        },
                                      ),
                                    ),
                                  ],
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildActionButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18, color: Colors.white),
      label: Text(label, style: TextStyle(fontSize: 12, color: Colors.white)),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'completado':
      case 'hecho':
        return Colors.green;
      case 'en progreso':
      case 'en proceso':
        return Colors.orange;
      case 'pendiente':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  String _traducirEstado(String estado) {
    switch (estado.toLowerCase()) {
      case 'hecho': return 'Completado';
      case 'en proceso': return 'En progreso';
      case 'pendiente': return 'Pendiente';
      default: return estado;
    }
  }

  String _formatStartDate(String dateString) {
    try {
      final DateTime dateTime = DateTime.parse(dateString);
      return '${dateTime.day.toString().padLeft(2, '0')}/'
             '${dateTime.month.toString().padLeft(2, '0')}/'
             '${dateTime.year}';
    } catch (e) {
      return 'Fecha Inválida';
    }
  }

  String _formatEndDate(String dateString) {
    try {
      final DateTime dateTime = DateTime.parse(dateString).toLocal();
      return '${dateTime.day.toString().padLeft(2, '0')}/'
             '${dateTime.month.toString().padLeft(2, '0')}/'
             '${dateTime.year} '
             '(${dateTime.hour.toString().padLeft(2, '0')}:'
             '${dateTime.minute.toString().padLeft(2, '0')})';
    } catch (e) {
      return 'Fecha Inválida';
    }
  }

  void _confirmDeleteProcess(BuildContext context, String processName) {
    final Color backgroundColor = Colors.white;
    final Color textColor = Colors.black;
    final Color darkGrey = Colors.grey[700]!;
    final Color primaryColor = Colors.red[900]!;

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: backgroundColor,
          title: Text('Confirmar Eliminación', style: TextStyle(color: textColor)),
          content: Text(
            '¿Estás seguro de que quieres eliminar el proceso "$processName"? Esta acción es irreversible y eliminará todos los datos asociados a este proceso (listas y tarjetas).',
            style: TextStyle(color: darkGrey),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('Cancelar', style: TextStyle(color: darkGrey)),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.of(context).pop();
                await _deleteProcess(context, processName);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: backgroundColor,
              ),
              child: const Text('Eliminar'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _deleteProcess(BuildContext context, String processName) async {
    try {
      final success = await widget.apiService.deleteProcess(processName);
      if (success) {
        setState(() {
          _projectsFiltered.removeWhere((p) => p.name == processName);
        });
        
        widget.refreshData();
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Proceso "$processName" eliminado exitosamente.'),
              backgroundColor: Colors.green[700],
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error al eliminar el proceso "$processName".'),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error de conexión al eliminar el proceso: $e'),
          ),
        );
      }
    }
  }

  void _showEditProjectDialog(BuildContext context, Project project) {
    final Color primaryColor = Colors.red[900]!;
    final _formKey = GlobalKey<FormState>();
    final _nameController = TextEditingController(text: project.name);
    String selectedStatus = ['pendiente', 'en proceso', 'hecho']
            .contains(project.estado?.toLowerCase())
        ? project.estado!.toLowerCase()
        : 'pendiente';
    DateTime startDate =
        DateTime.tryParse(project.startDate)?.toLocal() ?? DateTime.now();
    DateTime endDate = DateTime.tryParse(project.endDate)?.toLocal() ??
        DateTime.now().add(const Duration(days: 7));

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: const Text('Editar Proyecto'),
              content: Form(
                key: _formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Nombre del Proceso',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) =>
                            (value?.trim().isEmpty ?? true) ? 'Requerido' : null,
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        value: selectedStatus,
                        decoration: const InputDecoration(
                          labelText: 'Estado del Proceso',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'pendiente',
                            child: Text('Pendiente'),
                          ),
                          DropdownMenuItem(
                            value: 'en proceso',
                            child: Text('En progreso'),
                          ),
                          DropdownMenuItem(
                            value: 'hecho',
                            child: Text('Completado'),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setStateDialog(() => selectedStatus = val);
                          }
                        },
                      ),
                      const SizedBox(height: 14),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.calendar_today, color: primaryColor),
                        title: const Text('Fecha de Inicio'),
                        subtitle: Text(
                          '${startDate.day.toString().padLeft(2, '0')}/${startDate.month.toString().padLeft(2, '0')}/${startDate.year}',
                        ),
                        trailing: const Icon(Icons.edit),
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: dialogContext,
                            initialDate: startDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setStateDialog(() => startDate = picked);
                          }
                        },
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.event, color: primaryColor),
                        title: const Text('Fecha de Fin'),
                        subtitle: Text(
                          '${endDate.day.toString().padLeft(2, '0')}/${endDate.month.toString().padLeft(2, '0')}/${endDate.year}',
                        ),
                        trailing: const Icon(Icons.edit),
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: dialogContext,
                            initialDate: endDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setStateDialog(() => endDate = DateTime(
                                  picked.year,
                                  picked.month,
                                  picked.day,
                                  endDate.hour,
                                  endDate.minute,
                                ));
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () async {
                    if (_formKey.currentState!.validate()) {
                      Navigator.pop(dialogContext);
                      await _updateProject(
                        this.context,
                        originalName: project.name,
                        updatedName: _nameController.text.trim(),
                        newStatus: selectedStatus,
                        newStartDate: startDate.toUtc().toIso8601String(),
                        newEndDate: endDate.toUtc().toIso8601String(),
                      );
                    }
                  },
                  child: const Text('Guardar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _updateProject(
    BuildContext context, {
    required String originalName,
    required String updatedName,
    required String newStatus,
    required String newStartDate,
    required String newEndDate,
  }) async {
    try {
      final updatedProcess = Process(
        nombre_proceso: updatedName,
        startDate: DateTime.parse(newStartDate),
        endDate: DateTime.parse(newEndDate),
        estado: newStatus,
        progress: 0.0,
      );

      final updated = await widget.apiService.updateProcess(
        originalName,
        updatedProcess,
      );

      if (updated != null) {
        setState(() {
          final index = _projectsFiltered.indexWhere((p) => p.name == originalName);
          if (index != -1) {
            _projectsFiltered[index] = Project(
              name: updatedName,
              startDate: newStartDate,
              endDate: newEndDate,
              estado: newStatus,
              progress: _projectsFiltered[index].progress,
            );
          }
        });

        widget.refreshData();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Proceso actualizado correctamente'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al actualizar: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  String _parseToIsoDateString(String dateStr) {
    try {
      final parts = dateStr.split('/');
      if (parts.length == 3) {
        return DateTime(
          int.parse(parts[2]),
          int.parse(parts[1]),
          int.parse(parts[0]),
        ).toIso8601String();
      }
      return DateTime.now().toIso8601String();
    } catch (e) {
      return DateTime.now().toIso8601String();
    }
  }
}