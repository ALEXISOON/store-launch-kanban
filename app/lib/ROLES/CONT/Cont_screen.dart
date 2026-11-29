import 'package:flutter/material.dart';
import 'package:login_app/ROLES/CONT/cont.dart';
import 'package:login_app/ROLES/department_board_view.dart';
import 'package:login_app/super%20usario/panel/panel_graficas.dart';

class CONTScreen extends StatelessWidget {
  final String? processName;

  const CONTScreen({super.key, this.processName});

  @override
  Widget build(BuildContext context) {
    return DepartmentBoardView(
      processName: processName,
      departmentTitle: 'Contabilidad',
      matchKeywords: const ['contabilidad', 'cont', 'trade'],
      roleMode: BoardRoleMode.cont,
      fallbackDashboardBuilder: () => const DashboardCont(),
    );
  }
}