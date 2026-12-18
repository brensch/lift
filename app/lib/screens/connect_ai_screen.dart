/// The menu's Connect AI: the ways to connect one, as setup's bot step has
/// them, and the assistants already connected, each one revocable.
library;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../widgets/common/flat.dart';
import '../widgets/connect_ai.dart';

class ConnectAiScreen extends StatelessWidget {
  const ConnectAiScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final a = copy.connectAi;
    return Scaffold(
      appBar: AppBar(title: PageTitle(a.title)),
      body: ListView(
        padding: EdgeInsets.zero,
        children: const [ConnectAiSteps(), ConnectedBots()],
      ),
    );
  }
}
