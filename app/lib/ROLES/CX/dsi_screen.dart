import 'package:flutter/material.dart';
import 'package:login_app/ROLES/CX/cx.dart';
import 'package:login_app/ROLES/department_board_view.dart';
import 'package:login_app/super%20usario/panel/panel_graficas.dart';

class DSIScreen extends StatelessWidget {
  final String? processName;

  const DSIScreen({super.key, this.processName});

  @override
  Widget build(BuildContext context) {
    return DepartmentBoardView(
      processName: processName,
      departmentTitle: 'DSI / TI',
      matchKeywords: const [
        'dsi',
        'redes',
        'mesa de servicio',
        'dragontaill',
        'ti',
        'sir',
        'sd',
        'swt',
        'cx',
      ],
      roleMode: BoardRoleMode.cx,
      fallbackDashboardBuilder: () => const DashboardCx(),
    );
  }
}