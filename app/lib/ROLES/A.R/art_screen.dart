import 'package:flutter/material.dart';
import 'package:login_app/ROLES/A.R/ar.dart';
import 'package:login_app/ROLES/department_board_view.dart';
import 'package:login_app/super%20usario/panel/panel_graficas.dart';

class ARTScreen extends StatelessWidget {
  final String? processName;

  const ARTScreen({super.key, this.processName});

  @override
  Widget build(BuildContext context) {
    return DepartmentBoardView(
      processName: processName,
      departmentTitle: 'Infraestructura',
      matchKeywords: const ['infraestructura', 'a.r', 'arquitectura'],
      roleMode: BoardRoleMode.ar,
      fallbackDashboardBuilder: () => const DashboardAr(),
    );
  }
}