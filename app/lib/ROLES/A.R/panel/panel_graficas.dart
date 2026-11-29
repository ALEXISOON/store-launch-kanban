import 'package:flutter/material.dart';
import 'package:login_app/super%20usario/panel/panel_graficas.dart';

class PanelTrelloAR extends StatelessWidget {
  final String? processName;
  const PanelTrelloAR({Key? key, this.processName}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return PanelTrello(
      processName: processName,
      roleMode: BoardRoleMode.ar,
    );
  }
}
