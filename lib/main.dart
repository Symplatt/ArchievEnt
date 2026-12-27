import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'catalog.dart';
import 'detail.dart';
import 'home.dart';
import 'settings.dart';
import 'store.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(ArchievEnt(store: ArchiveStore()));
}

class ArchievEnt extends StatelessWidget {
  const ArchievEnt({super.key, required this.store});
  final ArchiveStore store;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'ArchievEnt',
    debugShowCheckedModeBanner: false,
    theme: archiveTheme(),
    locale: const Locale('zh', 'CN'),
    supportedLocales: const [Locale('zh', 'CN')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: _Library(store: store),
  );
}

class _Library extends StatefulWidget {
  const _Library({required this.store});
  final ArchiveStore store;
  @override
  State<_Library> createState() => _LibraryState();
}

class _LibraryState extends State<_Library> {
  late Future<void> _loading = widget.store.load();

  void _open(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _loading,
    builder: (_, state) {
      if (state.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (state.hasError) {
        return Scaffold(
          body: SafeArea(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('档案读取失败，未重置数据'),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () =>
                        setState(() => _loading = widget.store.load()),
                    child: const Text('重试'),
                  ),
                ],
              ),
            ),
          ),
        );
      }
      final store = widget.store;
      return HomePage(
        store: store,
        onCategory: (kind) => _open(CatalogPage(store: store, kind: kind)),
        onEntry: (entry) => _open(DetailPage(store: store, id: entry.id)),
        onSettings: () => _open(SettingsPage(store: store)),
      );
    },
  );
}
