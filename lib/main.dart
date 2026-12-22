import 'package:material_ui/material_ui.dart';

import 'build_info.dart';

void main() => runApp(const DemoApp());

class DemoApp extends StatelessWidget {
  const DemoApp({super.key, this.info = BuildInfo.current});

  final BuildInfo info;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pipeline Demo',
      theme: ThemeData(colorSchemeSeed: Colors.indigo),
      home: BuildInfoPage(info: info),
    );
  }
}

class BuildInfoPage extends StatelessWidget {
  const BuildInfoPage({super.key, required this.info});

  final BuildInfo info;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pipeline Demo')),
      body: ListView(
        children: info.isLocal
            ? const [ListTile(title: Text('Local build'))]
            : [
                _row('Build number', '${info.number}'),
                _row('Built at', '${info.builtAt}'),
                _row('Commit', info.shortCommit),
              ],
      ),
    );
  }

  Widget _row(String label, String value) =>
      ListTile(title: Text(label), subtitle: Text(value));
}
