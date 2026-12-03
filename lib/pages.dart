import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'store.dart';

const indigo = Color(0xFF3730A3);
const styles = <String, (IconData, Color, String)>{
  'trusted': (Icons.verified_user, Color(0xFF15803D), 'موثوق'),
  'spam': (Icons.warning_amber, Color(0xFFB45309), 'مزعج'),
  'blocked': (Icons.block, Color(0xFFB91C1C), 'محظور'),
  'allowed': (Icons.call_received, Color(0xFF64748B), 'غير مسجل'),
};

void toast(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

Widget badge(String type) {
  final s = styles[type] ?? styles['allowed']!;
  return CircleAvatar(backgroundColor: s.$2.withValues(alpha: .12), child: Icon(s.$1, color: s.$2));
}

Future<void> editRule(BuildContext context, {Rule? rule, String number = ''}) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => RuleSheet(rule: rule, number: number),
    );

class RuleSheet extends StatefulWidget {
  const RuleSheet({super.key, this.rule, required this.number});
  final Rule? rule;
  final String number;
  @override
  State<RuleSheet> createState() => _RuleSheetState();
}

class _RuleSheetState extends State<RuleSheet> {
  late final number = TextEditingController(text: widget.rule?.number ?? widget.number);
  late final name = TextEditingController(text: widget.rule?.name);
  late String type = widget.rule?.type ?? 'spam';
  late bool prefix = widget.rule?.prefix ?? false;
  String? error;

  @override
  void dispose() {
    number.dispose();
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(
            controller: number,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(labelText: 'الرقم', errorText: error),
          ),
          const SizedBox(height: 12),
          TextField(controller: name, decoration: const InputDecoration(labelText: 'الاسم أو الوصف')),
          const SizedBox(height: 12),
          Wrap(spacing: 8, children: [
            for (final t in types.entries)
              ChoiceChip(label: Text(t.value), selected: type == t.key, onSelected: (_) => setState(() => type = t.key)),
          ]),
          SwitchListTile(
            title: const Text('طبّق على كل الأرقام اللي تبدأ بده'),
            value: prefix,
            onChanged: (v) => setState(() => prefix = v),
          ),
          FilledButton(
            onPressed: () {
              final n = normalize(number.text);
              if (n.length < 3) return setState(() => error = 'اكتب 3 أرقام على الأقل');
              store.put(Rule(n, name.text.trim(), type, prefix), widget.rule);
              Navigator.pop(context);
            },
            child: const Text('حفظ'),
          ),
          if (widget.rule != null)
            TextButton(
              onPressed: () {
                store.remove(widget.rule!);
                Navigator.pop(context);
              },
              child: const Text('حذف'),
            ),
        ]),
      );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final search = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Widget step(String title, bool done, String method) => Card(
        child: ListTile(
          leading: Icon(done ? Icons.check_circle : Icons.error_outline, color: done ? Colors.green : Colors.orange),
          title: Text(title),
          trailing: done
              ? null
              : FilledButton(
                  onPressed: () async {
                    if (!await store.call(method) && mounted) toast(context, 'تعذر فتح الإذن');
                  },
                  child: const Text('تفعيل'),
                ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final n = normalize(search.text);
    final rule = n.length < 3 ? null : store.find(n);
    final today = DateUtils.dateOnly(DateTime.now()).millisecondsSinceEpoch;
    final blocked = store.log.where((c) => c['action'] == 'blocked' && (c['t'] as int) >= today).length;
    final active = store.role;

    return ListView(padding: const EdgeInsets.all(16), children: [
      AnimatedContainer(
        duration: const Duration(milliseconds: 500),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: LinearGradient(
              colors: active ? [indigo, const Color(0xFF6366F1)] : [const Color(0xFF475569), const Color(0xFF94A3B8)]),
        ),
        child: Column(children: [
          Icon(active ? Icons.shield : Icons.shield_outlined, size: 64, color: Colors.white),
          const SizedBox(height: 8),
          Text(active ? 'الحماية شغالة' : 'الحماية متوقفة',
              style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
          Text('مكالمات اتحظرت النهارده: $blocked', style: const TextStyle(color: Colors.white)),
        ]),
      ),
      const SizedBox(height: 12),
      step('تعريف المكالمات وحظرها', store.role, 'requestRole'),
      step('إشعارات التنبيه', store.notify, 'requestNotify'),
      const SizedBox(height: 12),
      TextField(
        controller: search,
        keyboardType: TextInputType.phone,
        textDirection: TextDirection.ltr,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(hintText: 'ابحث عن رقم', prefixIcon: Icon(Icons.search)),
      ),
      AnimatedSize(
        duration: const Duration(milliseconds: 250),
        child: n.length < 3
            ? const SizedBox(width: double.infinity)
            : Card(
                child: Column(children: [
                  ListTile(
                    leading: badge(rule?.type ?? 'allowed'),
                    title: Text(rule == null
                        ? 'مش موجود في قائمتك'
                        : '${rule.name.isEmpty ? 'بدون اسم' : rule.name} • ${styles[rule.type]!.$3}'),
                    subtitle: origin(n) == null ? null : Text(origin(n)!),
                  ),
                  OverflowBar(alignment: MainAxisAlignment.center, children: [
                    TextButton.icon(
                        onPressed: () => editRule(context, rule: rule, number: n),
                        icon: const Icon(Icons.edit),
                        label: Text(rule == null ? 'أضف للقائمة' : 'تعديل')),
                    TextButton.icon(
                        onPressed: () async {
                          final wa = n.startsWith('00') ? n.substring(2) : (n.startsWith('0') ? '2$n' : n);
                          if (!await store.call('open', 'https://wa.me/$wa') && context.mounted) {
                            toast(context, 'تعذر فتح واتساب');
                          }
                        },
                        icon: const Icon(Icons.chat),
                        label: const Text('واتساب بدون حفظ')),
                  ]),
                ]),
              ),
      ),
      SwitchListTile(
        title: const Text('احظر أي رقم مش في جهات الاتصال'),
        subtitle: const Text('الأرقام الموثوقة في قائمتك هتعدي'),
        value: store.blockUnknown,
        onChanged: (v) => store.setFlag('blockUnknown', v),
      ),
      SwitchListTile(
        title: const Text('احظر الأرقام المخفية'),
        value: store.blockHidden,
        onChanged: (v) => store.setFlag('blockHidden', v),
      ),
    ]);
  }
}

class RulesPage extends StatelessWidget {
  const RulesPage({super.key});

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 96), children: [
        Wrap(spacing: 8, alignment: WrapAlignment.center, children: [
          OutlinedButton.icon(
            icon: const Icon(Icons.copy),
            label: const Text('انسخ قائمة المزعجين'),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: store.export()));
              if (context.mounted) toast(context, 'اتنسخت، ابعتها لأصحابك');
            },
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.paste),
            label: const Text('استورد قائمة منسوخة'),
            onPressed: () async {
              final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
              final added = await store.import(text);
              if (context.mounted) toast(context, added == null ? 'القائمة غير صالحة' : 'اتضاف $added رقم');
            },
          ),
        ]),
        if (store.rules.isEmpty)
          const Padding(
            padding: EdgeInsets.all(48),
            child: Text('قائمتك فاضية\nأضف الأرقام المزعجة أو الموثوقة', textAlign: TextAlign.center),
          ),
        for (final r in store.rules)
          Card(
            child: ListTile(
              leading: badge(r.type),
              title: Text(r.name.isEmpty ? styles[r.type]!.$3 : r.name),
              subtitle: Text('${r.prefix ? 'يبدأ بـ ' : ''}${r.number}'),
              onTap: () => editRule(context, rule: r),
            ),
          ),
      ]);
}

class LogPage extends StatelessWidget {
  const LogPage({super.key});

  @override
  Widget build(BuildContext context) {
    if (store.log.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text('المكالمات الواردة من خارج جهات اتصالك هتظهر هنا', textAlign: TextAlign.center),
        ),
      );
    }
    final locale = MaterialLocalizations.of(context);
    return ListView(padding: const EdgeInsets.all(16), children: [
      TextButton.icon(onPressed: store.clearLog, icon: const Icon(Icons.delete_sweep), label: const Text('امسح السجل')),
      for (final c in store.log)
        Builder(builder: (context) {
          final n = c['n'] as String;
          final time = DateTime.fromMillisecondsSinceEpoch(c['t'] as int);
          final name = c['name'] as String;
          return Card(
            child: ListTile(
              leading: badge(c['action'] as String),
              title: Text(name.isNotEmpty ? name : (n.isEmpty ? 'رقم مخفي' : n)),
              subtitle: Text('${n.isEmpty ? '' : '$n\n'}${locale.formatShortDate(time)} • '
                  '${locale.formatTimeOfDay(TimeOfDay.fromDateTime(time))}'),
              trailing: n.isEmpty ? null : const Icon(Icons.edit_outlined),
              onTap: n.isEmpty
                  ? null
                  : () {
                      final rule = store.find(n);
                      editRule(context, rule: rule?.prefix == true ? null : rule, number: n);
                    },
            ),
          );
        }),
    ]);
  }
}
