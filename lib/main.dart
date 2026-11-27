
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const StudioApp());

class StudioApp extends StatelessWidget {
  const StudioApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'استوديو',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
            colorSchemeSeed: const Color(0xFF6C63FF),
            brightness: Brightness.dark,
            useMaterial3: true),
        builder: (c, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: const Studio(),
      );
}

// ---------- النموذج ----------
class El {
  String type, text, tap;
  double x, y, w, h;
  int color;
  El(this.type,
      {this.text = '',
      this.tap = '',
      this.x = 20,
      this.y = 20,
      this.w = 120,
      this.h = 50,
      this.color = 0xFF6C63FF});
}

const types = ['button', 'text', 'box', 'circle', 'input'];
final kv = RegExp(r'(\w+)=("[^"]*"|\S+)');

int hexToInt(String s, int d) {
  s = s.replaceAll('#', '');
  if (s.length == 6) s = 'FF$s';
  return int.tryParse(s, radix: 16) ?? d;
}

String hx(int c) =>
    '#${(c & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

(int, List<El>) parse(String src) {
  var bg = 0xFF12121A;
  final out = <El>[];
  for (final raw in src.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty || line.startsWith('#') || line.startsWith('//')) continue;
    final type = line.split(RegExp(r'\s+')).first.toLowerCase();
    final m = {
      for (final k in kv.allMatches(line))
        k.group(1)!: k.group(2)!.replaceAll('"', '')
    };
    double n(String k, double d) => double.tryParse(m[k] ?? '') ?? d;
    if (type == 'bg') {
      bg = hexToInt(m['c'] ?? '', bg);
      continue;
    }
    if (!types.contains(type)) continue;
    out.add(El(type,
        text: m['t'] ?? '',
        tap: m['tap'] ?? '',
        x: n('x', 20),
        y: n('y', 20),
        w: n('w', 120),
        h: n('h', 50),
        color: hexToInt(m['c'] ?? '', 0xFF6C63FF)));
  }
  return (bg, out);
}

String gen(int bg, List<El> els) {
  final b = StringBuffer('bg c=${hx(bg)}\n');
  for (final e in els) {
    b.write(e.type);
    if (e.text.isNotEmpty) b.write(' t="${e.text}"');
    b.write(
        ' x=${e.x.round()} y=${e.y.round()} w=${e.w.round()} h=${e.h.round()} c=${hx(e.color)}');
    if (e.tap.isNotEmpty) b.write(' tap="${e.tap}"');
    b.write('\n');
  }
  return b.toString();
}

const sample = '''bg c=#12121A
text t="استوديو التطبيقات" x=30 y=40 w=300 h=50 c=#FFFFFF
button t="اضغط علي" x=30 y=130 w=150 h=54 c=#6C63FF tap="msg:مرحبا بك"
input t="اكتب هنا" x=30 y=210 w=200 h=54 c=#00B8D4
circle t="اصطادني" x=200 y=330 w=90 h=90 c=#FF5252 tap="jump"
''';

const palette = [
  0xFF6C63FF, 0xFFFF5252, 0xFFFFB300, 0xFF00C853,
  0xFF00B8D4, 0xFFE91E63, 0xFFFFFFFF, 0xFF263238,
];

// ---------- الواجهة ----------
class Studio extends StatefulWidget {
  const Studio({super.key});
  @override
  State<Studio> createState() => _StudioState();
}

class _StudioState extends State<Studio> {
  final _code = TextEditingController(text: sample);
  final _rnd = Random();
  int _tab = 0, _bg = 0xFF12121A, _runBg = 0xFF12121A;
  List<El> _els = [], _runEls = [];
  El? _sel;
  double _cw = 300, _ch = 400;

  @override
  void initState() {
    super.initState();
    _apply(sample);
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final s = p.getString('code');
    if (s != null && s.trim().isNotEmpty) {
      _code.text = s;
      setState(() => _apply(s));
    }
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('code', _code.text);
  }

  void _apply(String s) {
    final r = parse(s);
    _bg = r.$1;
    _els = r.$2;
    _sel = null;
  }

  void _sync() {
    setState(() => _code.text = gen(_bg, _els));
    _save();
  }

  void _add(String t) {
    final e = El(t,
        text: {
          'button': 'زر',
          'text': 'نص',
          'box': '',
          'circle': '',
          'input': 'اكتب هنا'
        }[t]!,
        x: 30.0 + (_els.length % 5) * 20,
        y: 40.0 + (_els.length % 5) * 30,
        w: t == 'circle' ? 90 : 150,
        h: (t == 'circle' || t == 'box') ? 90 : 50);
    _els.add(e);
    _sel = e;
    _sync();
  }

  void _setColor(int c) {
    if (_sel != null) {
      _sel!.color = c;
    } else {
      _bg = c;
    }
    _sync();
  }

  void _act(El e) {
    final i = e.tap.indexOf(':');
    final a = i < 0 ? e.tap : e.tap.substring(0, i);
    final arg = i < 0 ? '' : e.tap.substring(i + 1);
    if (a == 'msg') {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text(arg), behavior: SnackBarBehavior.floating));
      return;
    }
    setState(() {
      if (a == 'move') {
        final p = arg.split(',');
        e.x += double.tryParse(p[0]) ?? 0.0;
        e.y += p.length > 1 ? (double.tryParse(p[1]) ?? 0.0) : 0.0;
      } else if (a == 'jump') {
        e.x = _rnd.nextDouble() * max(0.0, _cw - e.w);
        e.y = _rnd.nextDouble() * max(0.0, _ch - e.h);
      } else if (a == 'color') {
        e.color = 0xFF000000 | _rnd.nextInt(0xFFFFFF);
      } else if (a == 'grow') {
        e.w *= 1.15;
        e.h *= 1.15;
      }
    });
  }

  Future<void> _editDialog(El e) async {
    final t = TextEditingController(text: e.text);
    final a = TextEditingController(text: e.tap);
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: const Text('تعديل العنصر'),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(
                    controller: t,
                    decoration: const InputDecoration(labelText: 'النص')),
                const SizedBox(height: 8),
                TextField(
                    controller: a,
                    decoration: const InputDecoration(
                        labelText: 'الحدث عند الضغط',
                        helperText: 'msg:مرحبا | jump | move:30,0 | color | grow',
                        helperMaxLines: 2)),
              ]),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: const Text('إلغاء')),
                FilledButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('حفظ')),
              ],
            ));
    if (ok == true) {
      e.text = t.text.replaceAll('"', '');
      e.tap = a.text.replaceAll('"', '');
      _sync();
    }
  }

  // ---------- رسم العناصر ----------
  Widget _view(El e, bool live) {
    final col = Color(e.color);
    final onTap = live ? () => _act(e) : () {};
    final light = col.computeLuminance() > 0.6;
    final fg = light ? Colors.black : Colors.white;
    switch (e.type) {
      case 'button':
        return FilledButton(
            onPressed: onTap,
            style: FilledButton.styleFrom(
                backgroundColor: col,
                foregroundColor: fg,
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16))),
            child: Text(e.text, overflow: TextOverflow.ellipsis));
      case 'text':
        return Center(
            child: FittedBox(
                child: Text(e.text,
                    style: TextStyle(
                        color: col,
                        fontSize: max(10.0, e.h * 0.5),
                        fontWeight: FontWeight.bold))));
      case 'input':
        return TextField(
            decoration: InputDecoration(
                hintText: e.text,
                filled: true,
                fillColor: col.withAlpha(60),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none)));
      default:
        return GestureDetector(
            onTap: live ? onTap : null,
            child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: col,
                    shape: e.type == 'circle'
                        ? BoxShape.circle
                        : BoxShape.rectangle,
                    borderRadius:
                        e.type == 'circle' ? null : BorderRadius.circular(18)),
                child: Text(e.text,
                    style: TextStyle(
                        color: fg, fontWeight: FontWeight.bold))));
    }
  }

  Widget _editWrap(El e) {
    final sel = identical(e, _sel);
    return Stack(children: [
      Positioned.fill(
          child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _sel = e),
        onPanStart: (_) => setState(() => _sel = e),
        onPanUpdate: (d) => setState(() {
          e.x += d.delta.dx;
          e.y += d.delta.dy;
        }),
        onPanEnd: (_) => _sync(),
        child: Container(
            decoration: BoxDecoration(
                border: sel ? Border.all(color: Colors.white, width: 2) : null,
                borderRadius: BorderRadius.circular(12)),
            child: IgnorePointer(child: _view(e, false))),
      )),
      if (sel)
        Positioned(
            right: 0,
            bottom: 0,
            child: GestureDetector(
              onPanUpdate: (d) => setState(() {
                e.w = max(30.0, e.w + d.delta.dx);
                e.h = max(24.0, e.h + d.delta.dy);
              }),
              onPanEnd: (_) => _sync(),
              child: Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(
                      color: Colors.white, shape: BoxShape.circle),
                  child: const Icon(Icons.open_in_full,
                      size: 15, color: Colors.black)),
            )),
    ]);
  }

  Widget _canvas(List<El> els, int bg, bool edit) {
    return LayoutBuilder(builder: (c, box) {
      if (!edit) {
        _cw = box.maxWidth;
        _ch = box.maxHeight;
      }
      return Container(
          color: Color(bg),
          child: ClipRect(
              child: Stack(children: [
            if (edit)
              Positioned.fill(
                  child: GestureDetector(
                      onTap: () => setState(() => _sel = null))),
            for (final e in els)
              Positioned(
                  left: e.x,
                  top: e.y,
                  width: e.w,
                  height: e.h,
                  child: edit ? _editWrap(e) : _view(e, true)),
          ])));
    });
  }

  // ---------- التبويبات ----------
  Widget _designTab() {
    const icons = {
      'button': Icons.smart_button,
      'text': Icons.text_fields,
      'box': Icons.crop_square,
      'circle': Icons.circle_outlined,
      'input': Icons.edit_note,
    };
    return Column(children: [
      Expanded(child: _canvas(_els, _bg, true)),
      Container(
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 6),
        decoration: const BoxDecoration(
            color: Color(0xFF1E1E2A),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            for (final k in icons.entries)
              IconButton.filledTonal(
                  onPressed: () => _add(k.key), icon: Icon(k.value)),
          ]),
          const SizedBox(height: 8),
          SizedBox(
              height: 44,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final c in palette)
                  GestureDetector(
                      onTap: () => _setColor(c),
                      child: Container(
                          margin: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 6),
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                              color: Color(c),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white38)))),
                if (_sel != null) ...[
                  IconButton(
                      onPressed: () => _editDialog(_sel!),
                      icon: const Icon(Icons.edit)),
                  IconButton(
                      onPressed: () {
                        _els.remove(_sel);
                        _sel = null;
                        _sync();
                      },
                      icon: const Icon(Icons.delete, color: Colors.redAccent)),
                ] else
                  const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Center(
                          child: Text('اللون = الخلفية',
                              style: TextStyle(color: Colors.white54)))),
              ])),
        ]),
      ),
    ]);
  }

  Widget _codeTab() => Column(children: [
        Container(
            width: double.infinity,
            margin: const EdgeInsets.all(10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: const Color(0xFF1E1E2A),
                borderRadius: BorderRadius.circular(16)),
            child: const Text(
                'كل سطر = عنصر:\nbutton t="نص" x=30 y=100 w=150 h=50 c=#6C63FF tap="msg:مرحبا"\nالأنواع: button text box circle input | الأحداث: msg jump move color grow',
                textDirection: TextDirection.ltr,
                style: TextStyle(fontSize: 12, color: Colors.white70))),
        Expanded(
            child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                child: TextField(
                  controller: _code,
                  maxLines: null,
                  expands: true,
                  textAlignVertical: TextAlignVertical.top,
                  textDirection: TextDirection.ltr,
                  keyboardType: TextInputType.multiline,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
                  decoration: InputDecoration(
                      filled: true,
                      fillColor: const Color(0xFF0D0D14),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none)),
                  onChanged: (s) {
                    setState(() => _apply(s));
                    _save();
                  },
                ))),
      ]);

  Widget _runTab() => Stack(children: [
        Positioned.fill(child: _canvas(_runEls, _runBg, false)),
        Positioned(
            left: 12,
            bottom: 12,
            child: FloatingActionButton.small(
                onPressed: () => setState(() {
                      final r = parse(_code.text);
                      _runBg = r.$1;
                      _runEls = r.$2;
                    }),
                child: const Icon(Icons.refresh))),
      ]);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text(['التصميم', 'الكود', 'التشغيل'][_tab]),
          centerTitle: true),
      body: IndexedStack(
          index: _tab, children: [_designTab(), _codeTab(), _runTab()]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() {
          _tab = i;
          if (i == 2) {
            final r = parse(_code.text);
            _runBg = r.$1;
            _runEls = r.$2;
          }
        }),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.dashboard_customize_outlined), label: 'تصميم'),
          NavigationDestination(icon: Icon(Icons.code), label: 'كود'),
          NavigationDestination(
              icon: Icon(Icons.play_arrow_rounded), label: 'تشغيل'),
        ],
      ),
    );
  }
}
