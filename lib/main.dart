import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'pages.dart';
import 'store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  store.load();
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});

  ThemeData theme(Brightness b) => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: indigo, brightness: b),
        inputDecorationTheme:
            InputDecorationTheme(filled: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16))),
      );

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'مين بيتصل',
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: theme(Brightness.light),
        darkTheme: theme(Brightness.dark),
        home: const Shell(),
      );
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Refresh after permission dialogs and after calls.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) store.load();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) => Scaffold(
          appBar: AppBar(title: Text(['مين بيتصل', 'أرقامي', 'السجل'][index]), centerTitle: true),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: store.loading
                    ? const CircularProgressIndicator()
                    : store.error != null
                        ? Text(store.error!)
                        : switch (index) {
                            0 => const HomePage(),
                            1 => const RulesPage(),
                            _ => const LogPage(),
                          },
              ),
            ),
          ),
          floatingActionButton: index == 1
              ? FloatingActionButton.extended(
                  onPressed: () => editRule(context), icon: const Icon(Icons.add), label: const Text('رقم'))
              : null,
          bottomNavigationBar: NavigationBar(
            selectedIndex: index,
            onDestinationSelected: (i) => setState(() => index = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.shield_outlined), label: 'الحماية'),
              NavigationDestination(icon: Icon(Icons.contact_phone_outlined), label: 'أرقامي'),
              NavigationDestination(icon: Icon(Icons.history), label: 'السجل'),
            ],
          ),
        ),
      );
}
